# frozen_string_literal: true

# Tells a program that hangs from one that a busy Mac makes slow, by the CPU
# time that it and what it started use, and ends the one that hangs.
#
# On a busy Mac, a program can take many times as long as on an idle one, so a
# limit on how long it takes, however generous, can end a program that is only
# slow. There is none here. A program that waits for something that won't come
# is seldom found running and uses next to no CPU time, and one that goes round
# a loop uses CPU time without end. A busy Mac changes neither: a program that
# wants a processor and gets little of one is still found running, since `ps`
# shows a program that waits its turn for a processor as running.
class Watch
  # A program is waiting when, for IDLE seconds on the clock, it used under
  # FLOOR seconds of CPU time and was found running in at most one look in
  # SELDOM. With Ruby 4.0.10 on macOS 27.2, a Ruby that one thread holds in
  # native code used about 0.1 s in this long and was never found running, and
  # one that woke 100 times a second about 0.2 s and was found running in 1
  # look of 60.
  IDLE = 120
  FLOOR = 1
  SELDOM = 10
  # Seconds of CPU time past which a program goes round a loop.
  CPU = 300
  # Seconds to wait for one event in the same process, where CPU time says
  # nothing, since the wait uses some itself.
  EVENT = 60
  # Seconds between looks at a program, each of which runs `ps`.
  EVERY = 1

  # Seconds that a program has to say where it is before it is ended.
  ANSWER = 3
  # What the letters that `ps` gives stand for.
  STATES = { "T" => "is stopped", "Z" => "has ended", "R" => "runs" }.freeze

  # Runs the block until it returns true, for at most `seconds`, and says
  # whether it did.
  def self.await(seconds = EVENT)
    ends = Process.clock_gettime(Process::CLOCK_MONOTONIC) + seconds
    until yield
      return false if Process.clock_gettime(Process::CLOCK_MONOTONIC) >= ends

      sleep 0.01
    end
    true
  end

  # Runs a command, and returns what it printed on either stream and its
  # status, or nil when it was ended, with why at the end of what it printed.
  def self.capture(*command, **options)
    limits = options.slice(:idle, :floor, :cpu)
    options = options.except(*limits.keys)
    env = command.first.is_a?(Hash) ? command.shift : {}
    printed, writer = IO.pipe
    pid = spawn(env, *command, in: File::NULL, out: writer, err: writer, pgroup: true, **options)
    writer.close
    out = "".b
    # A piece at a time, so that what it printed is kept when it is ended. It
    # ends once nothing has the pipe open.
    reader = Thread.new do
      loop { out << printed.readpartial(4096) }
    rescue EOFError, IOError
      nil
    end
    program = Process.detach(pid)
    watch = new(pid, **limits)
    why = watch.wait(program, reader)
    out << "#{"\n" unless out.empty? || out.end_with?("\n")}(`#{command.join(' ')}` was #{why})\n#{watch.left}" if why
    [out.force_encoding(Encoding.default_external), (program.value unless why)]
  ensure
    printed&.close
  end

  # Ends a program, its group, and everything it started, which would outlive it.
  def self.kill(pid)
    unstressed do
      tree(pid, processes).each do |id, _|
        Process.kill(:KILL, id)
      rescue Errno::ESRCH
        next
      end
    end
  end

  # Runs the block with GC.stress off. A test under it watches its scripts, and
  # a look at one allocates enough to take minutes there.
  def self.unstressed
    gc_stress = GC.stress
    GC.stress = false
    yield
  ensure
    GC.stress = gc_stress
  end

  # Each process's parent, group, CPU time, and state, by its id.
  def self.processes
    IO.popen(%w[ps -axo pid=,ppid=,pgid=,time=,state=], &:readlines).to_h do |line|
      id, parent, group, time, state = line.split
      [id.to_i, [parent.to_i, group.to_i, time.split(":").reduce(0.0) { |sum, part| sum * 60 + part.to_f }, state]]
    end
  end

  # The program's own entry, and those of its group and of what it started.
  def self.tree(pid, all)
    children = all.keys.group_by { |id| all[id][0] }
    ids = [pid] | all.keys.select { |id| all[id][1] == pid }
    ids.each { |parent| ids.concat(children.fetch(parent, []) - ids) }
    all.slice(*ids)
  end

  # A line for each process of a program that was ended: its state just before,
  # and its command.
  attr_reader :left

  # `since` is when the program started, on the monotonic clock. A test can give
  # the time and the processes, since a busy Mac decides how much CPU time a real
  # program gets.
  def initialize(pid, idle: IDLE, floor: FLOOR, cpu: CPU, since: nil, every: EVERY,
                 clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }, processes: Watch.method(:processes))
    @clock = clock
    @processes = processes
    @pid = pid
    @idle = idle
    @floor = floor
    @cpu = cpu
    @started = @since = since || now
    @every = every
    # The most that each process has been seen to use, since `ps` gives none
    # for one that has ended.
    @used = {}
    @looked = nil
    worked(now)
    @before = 0.0
    @progress = ""
  end

  # Says that the program got somewhere, such as to its next test, so that the
  # limits count from here.
  def progressed
    @since = now
    @before = used
    @progress = " since its last progress"
  end

  # Waits for the threads to end. When the program hangs first, or the block
  # gives a reason, ends it, and returns how long it ran, how much CPU time it
  # used, and why.
  def wait(*threads)
    Watch.unstressed do
      until threads.all? { |thread| thread.join(@every) }
        why = (yield if block_given?) || overdue
        # It can end while it is looked at.
        next unless why && threads.any?(&:alive?)

        break end_program(why, threads)
      end
    end
  end

  # Why the program is taken to hang, or nil. Looks at it at most once in the
  # seconds between looks.
  def overdue
    return if @looked && now - @looked < @every

    look
    if used - @before >= @cpu then "it used over #{@cpu} s of CPU time#{@progress}"
    # By the time from before `ps`, which `look` went by: `ps` can take long too.
    elsif @looked - @worked_at >= @idle then "it used under #{@floor} s of it in the last #{@idle} s"
    end
  end

  # What to say of a program that is being ended. Call it while it runs.
  def report(why)
    look
    format("ended after %.0f s, having used %.1f s of CPU time: %s", now - @started, used, why)
  end

  private

  def end_program(why, threads)
    report = report(why)
    @left = states
    ask_where
    Watch.kill(@pid)
    # A process that left the group can keep a pipe open.
    threads.each { |thread| thread.join(EVERY) || thread.kill }
    report
  end

  def ids = Watch.tree(@pid, Watch.processes).keys

  def states
    IO.popen(["ps", "-o", "pid=,state=,command=", "-p", ids.join(",")], &:readlines).map do |line|
      id, state, command = line.strip.split(" ", 3)
      "  #{id} #{STATES.fetch(state[0], 'waits')}: #{command.to_s[0, 200]}\n"
    end.join
  end

  # A program ignores this signal unless it asks for it, as backtraces.rb
  # does.
  def ask_where
    # Linux has no such signal, and there the list of processes is all there is.
    return unless Signal.list.key?("INFO")

    ids.each do |id|
      Process.kill(:INFO, id)
    rescue Errno::ESRCH
      next
    end
    sleep ANSWER
  end

  def look
    @looked = now
    Watch.unstressed do
      tree = Watch.tree(@pid, @processes.call)
      tree.each { |id, (_, _, time)| @used[id] = [time, @used.fetch(id, 0)].max }
      @looks += 1
      @found_running += 1 if tree.any? { |_, (*, state)| running?(state) }
    end
    worked(@looked) if used - @worked_with >= @floor || (@looked - @worked_at >= @idle && @found_running * SELDOM > @looks)
  end

  # Running, waiting its turn for a processor, or in a wait of the kernel's that
  # nothing can interrupt, such as for a page of memory.
  def running?(state) = state.start_with?("R", "U")

  # Counts from here what shows that the program isn't waiting.
  def worked(at)
    @worked_at = at
    @worked_with = used
    @looks = 0
    @found_running = 0
  end

  def used = @used.values.sum

  def now = @clock.call
end
