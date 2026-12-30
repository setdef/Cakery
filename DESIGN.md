# How Cakery is built

This document explains how Cakery is built, for whoever changes it: which part may know which, how the office on a Mac takes a command, how the iPhone's screens fit together, and where AppKit and UIKit need care.

## The parts

`lib/` has six folders. Whoever opens it sees a bakery first, and only then how somebody gets at that:

| Folder | Has |
| - | - |
| `bakery/` | The bakery: what there is, with its rules, such as `order.rb`, `cake.rb`, and `oven.rb`. In a folder for each part of the work is what somebody does there, such as `orders/take_order.rb` and `customers/forget_customer.rb` |
| `adapters/` | What stands between the bakery and a screen, in a folder for each part of the work, such as `pantry/`, with its controller, presenters, and view models. `typing/` reads a number that somebody typed, such as 1 1/2 or 8 oz, and `formats/` another program's file or link |
| `screens/` | The office in `macos/`, the counter and the kitchen in `ios/`, what both have alike in `apple/`, and the pages of the `help/` |
| `storage/` | How what somebody did is kept, how the changes of two devices merge, and, in `icloud/`, the way to another device |
| `devices/` | What else the bakery has a device do: notifications, the calendars, the system's search, and Apple's log |
| `main/` | What puts all that together, for a Mac, for an iPhone and iPad, for a trial of the app, and with the sample |

**The folders say what the app is for, and the boxes of [Figure 22.2 in _Clean Architecture_](https://www.oreilly.com/library/view/clean-architecture-a/9780134494272/) say who may point at whom.** A folder for each box lost: `controllers/`, `use_cases/`, and `entities/` at the top would tell of every app alike, and taking an order would be one of 45 files. So a file's place in `bakery/` tells its box: what there is lies directly there, what somebody does lies a folder below, and beside that are the `input.rb` and `output.rb` of the same part of the work.

| Box | Where | May point at |
| - | - | - |
| Entities | `bakery/*.rb` | Nothing |
| Input data | `bakery/*/input.rb` | Nothing |
| Output data | `bakery/*/output.rb` | Nothing |
| Use case interactors | The rest of `bakery/*/` | Entities, input data, output data, `boundary.rb` |
| Controllers | `controller.rb` | Input data, `typing/` |
| Presenters | `presenter.rb`, `formats/`, `words.rb` | Output data, view models |
| View models | `view_models.rb` | Nothing |
| Data access | `storage/`, `devices/` | Entities, `boundary.rb` |
| What Ruby needs of a boundary | `boundary.rb` | Entities |
| Views | `screens/` | View models, `typing/` |

The figure's other arrows go to interfaces, which are in the signatures: whoever uses one owns it. So the bakery says what it needs of a store, a calendar, or a presenter, and these answer to that. A signature has no place for what Ruby itself needs of such a boundary, such as the errors that a store raises. That is in a `boundary.rb`, beside the use cases that it is for.

**Screens and storage aren't the only ways out of the bakery.** What reminds somebody, what writes into a calendar, and what the system's search finds each change for reasons of their own, and each is behind an interface that `bakery/` has. Nothing else has a boundary before a second thing stands behind it, since each is one more to keep.

**Nothing leans on Main.** `main/macos.rb` and `main/ios.rb` each put an app together in their `opening`, and may use everything. That is where a `Keeper`, with its folder and iCloud, becomes the bakery that the screens open, and where the presenters of the app are chosen. Another configuration is another file there, such as `trial.rb`. Whatever else answers the messages listed above `OpenBakery` can take the keeper's place, as `InMemory` in `opening_test.rb` does.

`bakery/`, `adapters/`, and `storage/` without `icloud/` are plain Ruby. So the rules can be read and tested without a screen, and both apps have the same ones. `use_cases_test.rb` loads them in a Ruby of its own, and fails when Step is there.

### What crosses to a screen

A screen is handed view models. One answers with texts, numbers, times, yes or no, lists and hashes of these, or other view models. The screen hands back ids and values of the same kind, in one act: `entry.enter(0, 2)`, `entry.write_down`. Both apps have the same view models, so they say and allow the same.

**To add something, ask what would make it change:**

| It changes when | It goes into | In the pantry |
| - | - | - |
| the bakery works in another way | `bakery/` | `SeePantry` finds what runs low and puts that first. `FillInShelf` says that nobody loses more than there is |
| somebody wants it said in another way | `adapters/`, in a presenter | `PantryPresenter` calls the first section "Running Low", and writes "6 short" |
| one app shows something else | the presenter of that app, and its view model | `MacPantryPresenter` makes a `ShelfRow` with a text for each column, and `PhonePantryPresenter` a `ShelfCell` with all amounts in one |
| Apple has another way to show it | `screens/` | The Mac has a table, and draws the level as a meter |

**A presenter never looks through things to find, compare, sort, or add up,** and a view model has nothing but what a presenter loaded. `pantry.shelves.select(&:low)` in a presenter is a use case's work: the next app would have to know that being low is worth asking about. `"#{Words.amount(-shelf.left, shelf.unit)} short"` is a presenter's, since `left` is decided already.

**A form has parts that are filled in by themselves.** Beside its controller and its view model, `House#draft` gives such a pair for the names of the flavors, for the allergies, for the photo, and for a person of the contacts. The name of a flavor that somebody is still typing changes nothing of the order, so the field asks the names alone, and not all of the form. `ChooseNames` is the same for every such field.

**A form takes the text that somebody typed, and reads the number in it itself.** `Numbers` remembers a text that isn't one, and the form says so and can't be written down until then. A screen that read the number would have to tell an empty field from "a few", and each app would do that in its way. A screen may name `typing/` all the same, which knows nothing of the bakery, so that a field turns red as somebody types.

**A screen looks again after a change.** A controller gives nothing back, and one change can alter more than the field that somebody was in. So a form reads all of its view model anew, and no screen has to know what depends on what.

**A screen hands in two things that it can't read either:** what the system gave the app as somebody chose a result of its search, and an invitation. The controller passes it on to `Invitations`, and the view model says what became of it. So no screen has to know whose bakery it is, or in which order iCloud and the folder have to hear of it.

**A list of ten years of orders makes a row once somebody gets to see it.** `ViewModels::Rows` has the ids of them all, and asks the presenter for a row by its place. Making each beforehand lost: with 22,000 orders, it would take longer than an act may.

Three other ways lost:

- **View models that hold an order, and make their words when somebody asks.** Each would be a presenter, a controller, and a view model in one.
- **One view model for both apps.** It would have what only the one shows, such as the texts of columns. What both have to say alike is in the use case, in the output, and in the presenter that both build on.
- **Screens that may read orders and cakes, and not name them.** Nothing can tell reading one from searching it.

**A use case answers in values, and a presenter says it.** `Cautions` finds out that a customer is allergic to something in a cake, and gives an `Output::Allergy` with the names. `CautionsPresenter` makes the sentence of it. So a use case doesn't change when somebody wants it said in another way, and a presenter never gets an order, which it could change or search. What the book calls an act, such as "Change of Message", stays with the use cases: it is kept in the journal, and `Facts` goes by one of them.

**An error gives a reason, and no sentence.** `NotKept` and `CannotOpen` have a name such as `:no_copy_made`, with what the system said of it. `TellingReasons` makes an `Output::Reason` of either, and `ReasonsPresenter` has the sentence. So storage says nothing to anybody, and the log has the name.

**What the system shows for the app is a screen too:** a notification, an event in a calendar, a result of the search. `RemindStaff`, `MirrorPickups`, and `SearchEntries` each say what there is, and are handed what makes the words of it, as `ElsewherePresenter` does. They know that by the interfaces `_TellsStaff`, `_NamesEvents`, and `_SaysResults`.

**A presenter decides, and a view does as it is told.** `CounterPresenter` works out the counter that a cake on show stands on: its colors, its tiles, and the grain of its wood. It gives a `Picture`, which is `Data` with nothing but numbers in it, and `Painter` in `screens/apple/` fills and strokes what is there. A view knows the presenter by the interface `_PresentsCounter` alone, which is all of it that the view is handed. So the looks are tested without a Mac. `CakePresenter` does the same for a cake, which a view asks for by `DrawnCake`: where each tier is, where the message goes, and how large its letters are. Only a system can measure letters, so the view measures them and asks the presenter what follows from that. `ICloudSharingPresenter` has the words for how a bakery is shared, and is all that says iCloud there: `ShareBakery` answers with a kind and with numbers. `ICloudPeoplePresenter` has those for several people in one bakery. `macos.rb` and `ios.rb` hand both in, as `Presenters::ICloud`, and an app that shares through something else hands in others.

**A menu is data before it is a menu.** `MacMenusPresenter` has the title, the key, and the action of every command on a Mac, and which of them change the bakery. `Menus` makes an `NSMenu` of a `Menu`, and decides nothing.

**No screen types a word.** What stands on a button that is always there, over a field, or as a title is in `MacNamesPresenter` and `PhoneNamesPresenter`, by the part of the work, and a screen asks for it by its name: `Named[:orders, :take_order]`. Main says whose names those are. Whatever depends on the bakery comes with the view model all the same, such as "Give Back" for what is owed. A field for each name in each view model lost: some 400 texts never change, and each would be copied at every look. `named_test.rb` fails when a screen types a text, and when a name is missing or nobody asks for it.

**`House` is where a screen gets everything from.** It is in `main/`, since it puts the parts together. It has the `Records` of the bakery, and gives a controller and a view model for whatever a screen asks for. `Desk` on a Mac and `Counter` on an iPhone have the `House`, and beside it what is only a screen's: which order is selected, and which screens are open. What a device has around the bakery is there before one is open, such as the help, the reminders, and the system's search, so `Around` beside it puts these together. `OrdersAtHand` puts together what there is of one order, and `CardsAtHand` the forms for a customer, an ingredient, a flavor, and a showpiece.

**`Opening` is what a screen has before there is a bakery to show.** It is in `main/` too, and gives a `House` once one is open. Its `door` is the controller that opens or begins one, with the view model. Each thing that can go wrong is a `Question` there with what somebody can choose, so both apps say the same of a damaged file. Only asking is up to the screens: a Mac asks in alerts, one after another, and an iPhone on a page whose buttons are pressed later.

**Where the two apps still differ, the device calls for it.** Anything else that differs is a fault:

- A Mac cancels an order at once, since Undo is a key away. An iPhone asks first and says the fee, since a swipe can be a slip.
- A Mac has a field for each number. An iPhone has a stepper for a small one, and wheels for the oven, beside which **Another Amount** takes any other.
- The office has what takes a large screen and time: a search by rules, the orders of years by their dates, and the plan of a day to print. An iPhone finds an old order by its customer, whose orders are all there.

### How the pantry is taken apart

The pantry is the part of the bakery to go by. Its files are in `bakery/pantry/`, `adapters/pantry/`, and `storage/`:

1. **Main gives a screen two things:** a controller, and a view model of its own. `House#pantry` makes both, and hands the same view model to the presenter.
2. **The screen tells the controller what somebody did,** such as that they look at the shelves with one selected, or the text that they typed at a place in a form. The controller makes a number of such a text, and tells the use case. It knows that by an input boundary alone, `_SeesPantry` or `_FillsInShelf`, and gives nothing back.
3. **The use case tells its output all that came of it, at once,** by the output boundary `_PantryOutput`: an `Output::Pantry`, with amounts in numbers. Both boundaries are the bakery's own, and name nothing of the adapters.
4. **The presenter loads the view model** with the texts, the numbers, and the flags that the screen shows, the names of its buttons, and which of them are gray.
5. **The screen reads the view model,** which is loaded by then, and moves what is there into its views.

**One use case can have several presenters.** The office's table, the list on an iPhone, and the number in the sidebar are each a view model that a presenter of its own loads from an `Output::Pantry`.

**What names iCloud is told apart from what comes of it.** `SharingPresenter` loads the view model, and takes the words from `ICloudSharingPresenter`. An app that shares through something else hands in others, and has the same view model.

**What a list asks of each row is a use case of its own.** `SeeOrder` says how an order stands, and `SeeOrderPage` also its warnings and its bill, which take a while to find out. The bytes of a photo, the ticket, and the event for a calendar are three more, since nobody needs them all at once.

**Seeing and doing are two use cases.** `SeePantry` has an output and can't write. `StockPantry` writes, and has nothing to show. So neither is ever made without something that it needs.

### What is an aggregate, and what comes right later

**An aggregate has only what must agree at every moment.** For everything else, ask whether somebody at a bakery could live with it being wrong for a while. Two devices without a network can both take an order, so whatever spans two things comes right later in this app in any case.

| Aggregate | What must agree at once | Knows by id |
| - | - | - |
| Ingredient | Its unit, and packages that are counted in it | |
| Delivery | An amount of one ingredient, which only adds up | The ingredient |
| Customer | Their name, phone, and allergies | |
| Flavor | Its name, what a tier takes of each ingredient, what it contains beside that, and its method | The ingredients |
| Showpiece | A name, and the cake that somebody sees by it | The flavors |
| Order | The cake, its price, its pickup, how far the work on it is, and whether its allergies are settled | The customer, the flavors |
| Payment | An amount for one order | The order |
| Each price, each limit of a day, and the chosen calendar | Only itself | |

A delivery isn't a part of its ingredient, since two that come in at once both count. How much a shelf has left is in no aggregate: `Pantry` works it out of the ingredients, the deliveries, and what the orders take. It can be wrong until somebody reaches for the lemons. In the same way, `Oven.at` works out what bakes from the orders, and `Diary` how full a day is. Two devices can each put a cake into the last place in the oven, and somebody at the bakery then sees two cakes and one place.

**An order is read with its customer and its flavors as they are at that time,** though they are no part of it. `Order#safe?` keeps a cake out of the oven that could harm somebody, and that rests on what the customer is allergic to, and on what each recipe contains now. Nobody at a bakery would accept that this comes right later. An order that had only the ids would leave each caller to ask, and one would forget. A change goes the other way: `Orders` writes the ids alone, and a customer or a flavor is saved by its own repository.

**A repository saves an aggregate, and says nothing of how.** `Ingredients` and `Deliveries` in `storage/` answer `_Ingredients` and `_Deliveries`, which are the bakery's. An ingredient never changes by itself, but gives another version, as `counted` does, so a use case has to `save` it. A repository that noticed changes by itself would need things that change.

**What a save writes counts.** `save` writes all of an aggregate, since whoever saves a form has seen each field, and what they saw counts from then on. That is how somebody settles what two devices don't agree on. A count of a shelf is another matter: whoever counts flour has looked at nothing else of it. So `Ingredients#save_count` writes that alone, and `save` leaves the count as it is. An order and the settings are changed a part at a time, so `Orders#save` and `Settings` take the names of the parts to write: `orders.save(order.cancel(20_00), :fee)`.

**An act saves several aggregates as one change,** by `UnitOfWork`, so that somebody can undo it as one. That is for the undo alone. No rule rests on it. `Acts` has the history of one window, so each window on an iPad undoes what somebody did there.

**`Records` has the repositories of the bakery that is open.** It builds them over one `Book`, has them read again what a change is about, and rings the `Bell`. `RemindStaff`, `KeepPickups`, and `KeepSearch` outlast a bakery, so they are handed all of the `Records` as another opens. Any other use case is handed only the repositories that it asks for, one by one, so its constructor says what it needs.

`pantry_repositories_test.rb` asks the same of the repositories over the journal and of those in memory, so a use case can be tested with either.

### What checks that

- **`boundaries_test.rb` reads the source.** It has the table of the boxes as its rules. It fails when a file names or requires what its box may not point at, when anything requires Main, when a view model sends a message such as `select` or `sort_by`, and when a screen goes round an object, as with `instance_variable_get`. It says which file did it, and in which line.
- **`crossing_test.rb` reads the signatures** of the view models, in `sig/bakery_view_models.rbs`. It fails when a public method takes or gives anything else than what may cross. `untyped` may not.
- **Steep holds the code to those signatures,** and so do `view_models_test.rb` and `opening_test.rb` while they run, since much of what the core gives is `untyped` to Steep.

A screen that names nothing of the bakery, and is handed only what those signatures allow, can't get at an order. What the checks can't see:

- `macos.rb` or `ios.rb` hands a screen something else than a view model.
- A screen compares or adds up what it was handed, such as two numbers.
- A presenter decides with an `if` what a use case should.
- An act gives something back. Its signature says `void`, which is anything to RBS. `Acts#act` gives `nil`, since what it had before was the block that undoes the act.

**An order from the book has its pickup as text until somebody asks for the time.** iOS takes a tenth of a millisecond to find the time of a date and an hour on the clock there (iOS 26.5 in the Simulator), and years of orders have a time each. The text sorts as the times do.

**Orders and cakes are values.** A change puts another version of the order in the place of the one before, so whoever holds an order holds an old version as soon as somebody changes it. Hold its id, and have a controller look again.

**A rule belongs to the business when somebody would follow it with pen and paper.** So what an order costs, which day has room (`Diary`), and what bakes at a time (`Oven`) are in `bakery/`. A bakery without a computer has all of these, too. That another name can mean another customer is there as well, in `EditOrder`, which finds it out from the other orders. What nobody would do on paper is in `storage/`: `OrderLabels` tells apart two orders that two devices gave one number, and `Taken` keeps sums, so that years of orders needn't be added up at each look.

**The repositories know nothing of fields.** They ask a `Book` for what is written there in the bakery's own terms, by the interface `_Book`: an order by its id, the payments, or a setting. They write a thing back, such as an `Ingredient`, or the parts of an order that are others now: `{ fee: 0 }`. `Book` has the fields of each thing, and `Reading` makes orders and customers of them, by the forms in `Forms`. Only these know what a field is called, or how a time is written.

**One object for all of it lost,** with every repository, the diary, the oven, and what tells the screens of a change. Each use case could then reach everything, and no signature would say what one needs.

## What somebody can be allergic to

The app has no list that a baker can't add to. `KnowAllergens` has the nine that US law calls major and every other word that somebody wrote down for a customer, an ingredient, or a flavor. So nobody has to keep such a list, and two devices never have two of them.

- **Words are compared by what they can mean** (`Allergens.match?`), since a customer who said "dairy" is in danger from a cake whose recipe says "Milk". Where a word can mean two things, it matches both. "Nuts" is tree nuts or peanuts.
- **An ingredient brings along what is in it.** A flavor's `contains` is only what somebody wrote down beside that, and `allergens` has both. So a recipe that takes butter warns of milk, whoever wrote it.
- **`nil` isn't `[]`.** `contains` is `nil` until somebody says what is in an ingredient. Until then the order has a warning (`Order#doubts`), and so has an allergy that no recipe speaks of, such as one that is misspelled. Someone who sees no warning takes the cake for safe.

- **Nobody takes an order whose warning they had no chance to see.** On a Mac, a name counts as soon as it stands in its field (`Picks`), and an order waits once for what the end of the typing brings. On an iPhone, a sheet notes which warnings have been in sight (`DraftFields#see`), and goes to any other before it is done. Both say in words why the order waits, for a beep and a scroll leave somebody to guess. A question before each order lost: somebody who has read the warning would have to answer it all the same.

Two other ways lost. A list that somebody edits in the settings leaves whoever takes an order without the word that the customer has just said. A name for each allergen by its id lets a warning go by equality, and says nothing of a word that nobody has listed.

**An order has its own allergies beside those of its customer,** and both count. What is known of a customer can be wrong for years without looking wrong, as when somebody writes an allergy on the card of another one with the same name. So an allergy that goes from there stays with the order, and one that comes there counts for every order at once.

**Silence isn't an answer.** `Order#asked?` is true once there is an allergy, or somebody said that there is none.

**No cake is baked or handed over before `Order#safe?`.** `AdvanceOrder` refuses, whoever asks, so no screen can go round it: a drag onto the oven is refused as a button is. `MoveOrderOn` asks first, and goes on once somebody has answered. It knows which question comes when, so a screen only shows each one that there is. A `Settlement` says which allergies were settled, for which cake, and what that contained, so it settles nothing of another cake or of a new brand of flour. It is one value in the book, since its parts make sense only together, and a merge of two devices must not mix them.

## How it is kept

Both apps keep their bakery in a `Folder`. `Sample.records`, whose `NoJournal` and `NoPhotos` keep nothing, is for the tests.

`Journal` is one file that is only added to, with a line for each thing that somebody did. `Facts` works out from the changes what is so. `Book` has both: it writes a change to the journal, has the drive write what is in its memory, and only then lets anybody see the change. So what a screen shows is kept, and the only change that the end of the program or of the power can take is one that no screen has shown.

Each line has a checksum. **A last line with no end is a change that was cut short,** which the journal takes away. **Any other line that can't be read is damage.** Then nothing opens the file for the app, and it stays as it is, since a guess at what it meant could cost the owner more than the line.

**A file whose lines are whole can still be one that the app can't understand,** after a fault in either, or when a later version of the app wrote it. So `ShowAll` asks for whatever a screen can as the bakery opens, of what changed since the checkpoint, or of all of it where there is none. Whatever reading it raises becomes a `NotUnderstood`, so that a screen has one thing to answer, and the app never runs with nothing to show.

**Trap: Ruby's `write` keeps what didn't fit on a full disk,** and writes it before whatever comes next. The next change then follows half of the one that failed. `Journal` writes with `syswrite`, and cuts the file back to its last whole line after an error.

Five other ways lost:

- **One file of JSON, written whole at each change.** It takes longer each year, and every save puts all of it at stake.
- **A file for each order.** An act that changes two things could end half done.
- **`PStore`.** It reads with `Marshal`, which runs what a damaged or foreign file says.
- **SQLite.** It is safe, and quicker with more data than a bakery has. Its gem has to be compiled for the iPhone, the system's library takes C declarations, and the merging would need what `Facts` has all the same.
- **Core Data with CloudKit.** Nobody could read or test how two changes merge without Apple's frameworks.

### Opening quickly

With ten years of orders, some 120,000 changes, most of an opening went into reading each of them again. `Checkpoint` is a file beside the journal with what the facts were after so many bytes of it. The app then reads only the changes that came later.

- **Nothing rests on it.** It has the checksum of the bytes that it was made of. When the journal doesn't begin with these, or a line of the checkpoint is damaged, the app reads the journal from its beginning. So damage to the journal is found as before.
- **What no screen shows as the app opens stays a text until somebody needs it.** That is who wrote each field, which only a change to a thing or a question about it asks for, and then for 400 things at a time (`Facts#read_writers`). So are the ids of the changes (`Known`), which count only when a change comes from another device. When such a line is whole and makes no sense, the app reads the journal up to where the checkpoint was made, which says the same. That takes a second or two, once.
- **It goes whenever the journal is written anew** (`Journal.write`), and before that. It has the words of customers, and must not have them longer than the journal.
- **The app makes it once it is open,** in pieces of some 10 ms (`Book#prepare`), when the journal has a megabyte more than the last one knows of. The facts can't change while it is made, so whatever somebody does then begins it anew.
- **It counts only for the code that makes facts of a journal in the same way** (`Checkpoint.maker`), by a digest of the five files that do so. An update that changes one of them reads the whole journal, and says so in a window. Another way lost: a number that somebody raises with such a change, which holds only if everybody thinks of it, in versions that aren't written yet too.
- **Any other update opens from it, and first finds out whether it can show all of it** (`Checkpoint#shown?`), by a digest of what there is in `bakery/` and of all of `storage/` but `icloud/`. That takes a fifth of a second with ten years of orders, where reading the journal takes two. The app then makes the checkpoint anew. One digest of all these files for both lost, since nearly every update changes some of them.

Reading years of orders makes as few objects as it can, since Ruby takes time for each as it makes it, and again in every collection for as long as the app runs. `Forms::Alike` makes the prices, the sizes, and the times in the oven once for all orders that have the same. The journal is read once, line by line, for damage and for its changes.

On a Mac, `main.rb` turns Ruby's collections off until the app has something to show or to ask, since nearly all that is made until then stays. From then on, they are on: somebody can leave a question there for hours, and what they choose can be the changes of years.

**Trap: what is read later can keep the whole file in memory.** A block refers to every variable around it, and an array that `shift` or `take` cuts from another shares its memory. So `Checkpoint` makes each block in a method of its own, and each list of them afresh.

**Trap: `File#pos` in a loop of `gets` has Ruby read the same block of the file again for each line.** Count the bytes of the lines instead.

Three other ways lost. Making it as the app ends has somebody wait for that, and iOS ends an app without a word. A thread of its own for it holds Ruby's lock for up to a tenth of a second at a time. Showing the orders of today first, and reading the others after that, would have each screen say for how much it can't speak yet.

### The folder

`Folder` has the journal and the photos, and is what an owner copies, brings back, and erases.

- **A photo is a file that is named for the digest of what is in it.** The order has that name and never a path, since the folder can move, and another device has another one. A photo that arrives twice is one file. It stays when an order lets go of it, so that an undo finds it. **The app finds a photo by its name, in whichever field that is** (`Photos.names_in`), so it copies, shares, and forgets the photos of things and fields that it doesn't know. A name is 64 hexadecimal digits and the whole of a text, which nothing else in the book is. A name in an order without a file here is a photo that another device has yet to share (`LookUpOrder#photo_to_come?`).
- **A journal that goes out of use is set aside, and never deleted,** when a copy comes back or the owner goes on after damage. It has its second name before the other journal takes its first, so there is a whole one at every moment.
- **The journal goes into a copy last,** so that half a copy isn't taken for a whole one. `PlainCopy` copies its bytes, up to where it ended when somebody chose the copy, and only looks through them for the names of photos. So a photo that an order let go of is in the copy too.

### A copy that comes back

`ComingBack` puts a copy in the place of the bakery, with a password or without. All that takes long happens in the folder `Copy Coming Back`, inside the bakery's: the copy is opened, checked, and read, and its photos and a checkpoint are made. The bakery stays open until then, so whoever stops has every window as it was, and what other devices share meanwhile still arrives.

- **The bakery is the other one from the moment that the copy's journal is renamed into its place.** Before that, whatever goes wrong or ends the app leaves the bakery as it was. After it, only the photos have yet to be moved, and the next opening does that if the app ended (`ComingBack.settle`).
- **The next opening has to tell which side of that it is on.** The file `Ready` is there once nothing is missing. With it and without a journal in the folder, the journal has gone into the bakery, and the photos follow. In any other case, the app deletes all of the folder, `Ready` before the rest: a copy that somebody gave up on would otherwise look like one that came back, once its journal is deleted. The photos go last, since those of a locked copy may not stay in a bakery that it never became.
- **Whoever brings a copy back holds the folder meanwhile** (`ComingBack.hold`), by a lock of the system's. Another opening of the bakery would otherwise delete the folder under it, and the bakery would come back without its photos. The lock of the journal isn't enough, since nobody has a damaged bakery open.
- **Somebody can be forgotten on another device while the copy is got ready,** and the copy has their words. So the app looks at the bakery's journal once more in the turn that replaces it, and reads the copy anew if there is somebody else to forget.
- **The checkpoint is made of the facts that the check has made already.** The bakery then opens from it, in a fourth of the time.
- **The copy is only read.** An owner can keep it where nobody may write.
- **A copy in iCloud Drive can have yet to come to the device,** and whoever reads such a file waits for it. So `CopyInICloud` has Foundation's `NSFileCoordinator` get it first, and reads nothing itself. Its states and errors are the system's, and it says only what it knows: how many files of a folder are here, and of one file nothing.
- **One locked file comes before the question for its password,** in a window or on a page of its own (`OpenBakery#fetch`), since nobody can tell before that whether it is locked, or whether a password is right. A folder comes in the window that brings it back, before the bar begins (`AfterFetching`). Whether all of a folder is here takes a look at each file, up to a second with 3,000 of them, and a window of its own would only flash.

Two other ways lost. Closing the bakery first is simpler, but whoever stops then waits for it to open again, and loses the windows that they had open. A bar for opening a locked copy and another for the rest would come to an end that is none.

**Trap: iOS cancels what waits for a file as it suspends the app,** with the same error as `cancel`. `CopyInICloud` then asks again. Foundation's header says so.

### A copy that a password locks

`LockedCopy` makes one file of a copy, and an ordinary copy of such a file. In the file is a tar archive with the folder that `Folder#copy_to` would make, locked by [`Age`](#the-form-of-a-lock).

- **It has the bakery as it was when somebody chose it.** The journal only grows, and one that is written anew is another file. So `lock` opens the journal, notes how long it is, and reads that much, whatever comes after.
- **Its size goes by steps** (`LockedCopy.step`), with zeros at its end, since somebody could otherwise work out from it how many orders there are.
- **What was in it is in the folder of [a copy that comes back](#a-copy-that-comes-back) until it takes the bakery's place.** The app deletes that folder whatever comes of the copy. After the app was ended, the next opening does so. The folder is in the bakery's, so the photos move into place, and nobody waits for each to be written twice.
- **An archive can be from anybody.** `take_out` writes only a journal and photos, by names of its own, and passes over whatever else is there.

**`LongWork` does it in pieces** on the thread of the screens, which call `go_on` between two turns of somebody's. It is a `Fiber`, so the code reads as if it were done at once, and an `ensure` in it cleans up when somebody stops it. A thread for all of it lost, for [the reason that a checkpoint has none](#opening-quickly). Only the work on the password has a thread, and the wait for the drive (`Turns#elsewhere`), since Ruby's lock is free during both. So has the look whether `Records` can be made of a copy that comes back, which has no pieces: for that third of a second, others get their turn a tenth of a second late. The drive writes what there is after every 64 MB, since nobody can say how far it is with a gigabyte at the end.

**On a Mac, `CopyWindow` shows a copy that is being made or brought back,** and does its work from a timer. One that is being made leaves the rest of the office alone, and outlasts the bakery that is open. One that is being brought back is modal, since it takes the place of what somebody would work on. A copy that is back within a tenth of a second has no window or page, which would only flash (`CopyUnderWay#begin`). `PasswordQuestion` empties its fields once somebody has answered, and gives them a content type, by which a password manager finds them.

**On an iPhone, `Copies` makes one, and outlasts the settings that somebody chose it in.** `Opening` has it, so that the bakery's screens can go meanwhile. `CopyRow` shows how far it is, by an `NSProgress`. Once it is ready, `Copies` waits until no alert is open and no screen is on its way, and then shows the system's picker over wherever somebody is. Whoever cancels that keeps a locked copy until the app ends. The app deletes one without a password, which anybody could read. iOS has an app present one screen at a time, and drops another without a word to the app. `BringingBack` brings a copy back on a page that covers the bakery, and goes on only once that page is there: UIKit doesn't take a screen away that is still on its way in. The page stays until the bakery of the copy is open.

**`JudgePassword` says whether a password is too easy to guess,** with the gem `zxcvbn`, which knows common words, names, and patterns, and gets the bakery's name too. It is the one gem that the app needs beside Step's. A rule by length or kinds of letters lost, since it takes "passwordpassword" or "Buttercream#1" for good.

- **Of the two gems in plain Ruby, `zxcvbn` 1.0.0 has 8 MB in memory and takes 34 ms to load.** `zxcvbn-ruby` 2.0.1 has 41 MB and takes 320 ms, for nearly the same answers.
- **It is loaded once somebody types a password,** and never as the app opens.
- **Only the first 64 characters count.** 200 can take it more than a second.

### The form of a lock

`Age` locks bytes with a password, in [the form of the program `age`](https://c2sp.org/age). OpenSSL, which comes with Ruby, has every cipher. The code here only puts them together as that specification says: `Header` has the first lines, which say how a password opens the file, and `Writer` and `Reader` the chunks after them.

- **There is code for this because no gem was found for it,** and because an owner has to be able to open a copy in ten years without this app. Several programs that aren't of this project open the form.
- **What its authors publish for testing is in `test/age/`,** and `age_test.rb` holds the code to it, the files that have to fail among them. It leaves out those for text in place of bytes, and for keys in place of a password. Most of the others are for a key, so the test gives their header and their chunks the key of the file itself.
- **A `Reader` finds out only at the very end that a file was cut.** Nothing that it gives counts before all of it was read.
- **The factor in the file says how much memory a password takes,** and anybody can write a file. So `Age::MOST` refuses more than 512 MB before anything is worked out. iOS ends an app that asks for too much, without a word.
- **A wrong password and a damaged first line look the same.** After those, what isn't as it was is damage, and the message says so.

Four other ways lost:

- **Apple Encrypted Archive.** It refuses a password under 20 bytes, and a guess takes 0.05 s (macOS 27.2.1). No specification of it was found, so only Apple's programs are sure to open it.
- **The same, with the password worked on first,** so that a guess takes longer. No other program could then open a copy with the password.
- **Zip with AES, by `rubyzip`.** Its 1,000 rounds of PBKDF2 make a guess quick.
- **CommonCrypto,** which Step can call. The form of the file would be this project's own.

**Trap: OpenSSL is loaded by the first use of its name,** and RubyGems, whose archives `LockedCopy` writes and reads, by the first copy. A Ruby can lack either. So ask `LockedCopy.possible?` before you offer a lock.

### A photo on its way

A photo can take long to come, since one of the library can be in iCloud. So a screen hands the view model something that brings it, and not its bytes: `PhotosOnTheWay` asks for them, keeps them once they come, and says meanwhile which orders wait. A `ChosenPicture` brings one from the library, a file, a drop, or the camera alike, through an `NSItemProvider`, which gets it from iCloud where it has to, and says how far it is.

- **The order is the one that it was chosen for,** whatever somebody has selected when it comes.
- **A draft that waits for one can't be written down,** or the order would go without what somebody chose, and nobody would say so.
- **What a screen can't take any more is stopped:** as a sheet or the window of a new order closes, and as the bakery that is open gives way to another, or to a copy. That last is `OpenBakery`'s, which alone knows when. A photo that came later would be written to a file that is closed.
- **`KeptPicture` shrinks each one with ImageIO,** which turns it upright and leaves the place where it was taken out, without having the whole of a large photo in memory. It does that on the thread that brought the bytes, so the screens go on. ImageIO reads more formats than `UIImage` or `NSImage` give as JPEG, and one class does it for both devices.
- **The picker of the library is asked for a compatible format,** since a camera can make one that only newer systems read.

Two other ways lost. An alert over the sheet, with the progress, would stop the rest of the app. Having somebody be done with a sheet at once, and adding the photo to the order later, would change an order after they closed it, with an act of its own to undo, and nowhere to say that it failed.

### A person of the contacts

A screen hands the order a name and numbers, which `ContactCard` takes of the `CNContact` that the system's picker gave, and nothing else of them goes into the bakery. `TakeContact` has the rules, and each question of its as data, so both apps ask the same. The order changes once, after the last answer, so one undo takes the whole choice back, and whoever cancels a question changes nothing.

- **Only a customer of the same name and number is taken without a word.** By name alone, two people of one name would become one, and by number alone, a family.
- **Another person in the place of a customer is a new customer,** and not a new name for the one there.
- **What somebody typed of the allergies stays with the order,** whether its customer is new or one whom the bakery knows, also what they added to a known customer whom the order leaves. One that is lost warns nobody.
- **The Mac offers it only in an app that says why it would see the contacts.** Apple says of the iPhone's picker that it asks no leave, and nothing about that of the Mac's.

An iPhone has the system's picker choose among several numbers, by showing the person's card. A Mac's popover gives a person, and the bakery asks which number: with numbers to click in the popover, somebody without one couldn't be chosen.

### The look of a message

A message has its words in the field `message`, as every version of the app reads them, and in `lettering` the same words in pieces, each with its look: `[["Happy Birthday ", {}], ["Wren", {"color": [0.9, 0.2, 0.4], "size": 1.5, "style": ["bold"]}]]`. A piece says only what differs from the rest of the message, and a message without a look has no `lettering`.

- **`message` counts.** An older version changes it alone, and so the two can differ. `Lettering#for` then leaves their look to whole words that are the same from the beginning on, or from the end, and gives the others none. It goes by nothing but the two fields, so every device has the same result.
- **`Cake` keeps the two together.** Its `lettering` always has the words of its `message`, whichever of them somebody changes.
- **A part of a look that this version can't read stays as it is,** and so does what a later version adds to one. The words are then drawn without that. Of a field that isn't a list of such pieces at all, only the message shows, and somebody who gives a word a look then loses the rest of that field.
- **`Letters` makes the same letters for each device,** with a font class and a color class that it is given. Most fonts for cakes have no italic letters, and some no bold ones. Those are slanted or thickened then, so that a style shows in every font.
- **A size is drawn beside the others.** The whole message is as large as its tier has room for, so making all of it larger changes nothing, and `Lettering#painted` doesn't keep that.

Five other ways lost:

- **Places and lengths beside the message.** After another device changed the words, a look would be on words that nobody gave it.
- **Marks in the message,** as HTML has them. An older version would show them on the cake.
- **Rich text of Apple's.** It has points and the names of fonts, and nobody could read or test it without Apple's frameworks.
- **One field in the place of `message`.** An older version would show no message.
- **A thing for each piece.** An older version forgets a customer's orders, and wouldn't know that these belong to one.

### Forgetting a customer

Somebody who asks to be forgotten has to be gone from a file that is otherwise only added to. `Book#forget` writes the whole journal again without the personal words, and puts it in the place of the other at once. The orders stay, for the money and the pantry.

- `Forgetting` lists what stays of each kind of thing, so a field that nobody thought of goes.
- **A later version can forget a kind of thing that this one doesn't know,** and has never forgotten. All of it goes but its marks, such as `here`. Of a payment, a delivery, and a showpiece, what the money, the pantry, and the drawing take stays.
- **The field `kept` of a thing has the names of the fields that say nothing of anybody,** beside those that the first release has in `Forgetting::IMPERSONAL`. Nothing in this version writes it. A later version that adds such a field has to write it with that, and not only as it forgets somebody, since an older one can be the one that forgets. What this version knows to be personal goes all the same. Another way lost: keeping whatever the change that forgets leaves alone. Words can arrive later, from a third device, in a field that nobody had filled by then.
- The change that forgets stays in the journal. So other devices forget too, words that arrive later from a device that was offline are taken out, and a copy from before that comes back has them taken out.
- What was set aside goes as well.
- **The change that forgets has the names of the photos,** as `photos_gone`. By then, nothing else says which photos an order ever had, and every device that takes the change in has to delete them, whatever kind of thing they belonged to. One stays that something else has, which nobody has forgotten (`Folder#gone`).
- **A change that [stays out](#sharing) can have a photo of somebody who is forgotten here.** `Folder#forget_what_stays_out` has that go too, whichever of the two comes first.
- Nothing undoes it. A screen has to ask first. `ForgetCustomer` clears the history too, whose blocks have the words.
- **It doesn't reach the copies that an owner made,** which are wherever they put them. A screen has to say so.

### The sample

Everything in the sample is marked `sample`, so it can be deleted in one step. A customer of the sample who has an order that somebody entered stays, and loses the mark. The flavors and the ingredients are what every bakery begins with, and have no mark.

**A count of a shelf is of what was entered and of the sample together,** since somebody who looks around sees one number. The count's correction leaves the sample out, and a delivery that is marked `sample` evens out what the shelf has from it. So the shelf shows what somebody counted with the sample, without it, and on a device that never had it.

**Trap: an amount that is worked out beside the sample and then kept has the sample in it.** Deleting the sample doesn't put that right, and neither does another device. Keep what somebody entered, and leave the sample out of what the app adds to it. Two things that the app suggests do count the sample: the number of a new order, and its day of pickup, which passes over days that the sample fills. Both stay as they were once the order is written down, since the customer has heard them.

`Shareable` takes the sample out of what goes to another device. It reads the journal from its beginning, because a payment for an order of the sample has no mark, and only the change that made it says which order it is for.

**Trap: a mark that is only taken off leaves other devices with half a customer.** They never had the change that wrote the name. So `KeepCustomers` writes all of the customer again as it takes the mark off, and nothing undoes that, since the customer can be on another device by then.

### Two devices

Each field that a change writes has the ids of the changes whose values it replaces. So the facts tell a change made after another from one made without knowing of it, with no clock.

- **Changes to different fields are both kept,** since each field stands alone.
- **Of two changes to one field, made apart, the later by the clock counts.** `Facts#others` has the value that lost, on every device, until somebody writes the field again.
- **A clock that is wrong decides only between changes that were made apart.** Whoever changes the field next replaces its value, whatever year the clock had.
- **What every bakery begins with loses to what somebody entered,** whatever the clocks say. A device that can't tell whether iCloud has a bakery writes the first flavors and shelves when it is set up, and that can be long after an owner changed them on another. `Facts` knows that change by its `act`, since the files that owners have say nothing else of it.
- **A kind of thing or a field that a version doesn't know is kept and passed on.** So a field never gets another meaning: a later version that needs one adds a field with another name. `Journal::VERSION` is 1 in the first release, and goes up only when an earlier version would do harm with the file, and that version then refuses to open it.

- **A later version always writes the fields that the first release needs,** such as the pickup of an order, whatever it writes beside them. `NEEDED` in `later_version_test.rb` lists them, and the test fails when this version needs another field, or no longer needs one of these.
- **What the first release takes a value for binds every later version,** since nobody can change that release anymore. A text stays a text. Each kind of phase in the oven but "Preheat" is in minutes. `cents`, `amount`, and what `used` has are numbers that add up. A look is a hash after its words. A list gets longer only at its end, and not where an addition would count as one more tier, flavor, or allergy. A journal is lines with a checksum, and its first line has the version. Anything else keeps an older device from having the change, or from opening the file.
- **A number can be past what this version offers,** such as another step of the piping. It stays, and so does the price that goes by it. The cake is drawn with the most that this version knows. A slider or a stepper stands at its end then, so `FillInCake#step_piping` and `step_tiers` take nothing from it before somebody moves it.
- **An order can be at a stage that this version doesn't know,** which has the name that the later version gave it. All that this version can tell is whether the cake was baked: something of its `work` says so, such as what it took. Until then, the pantry keeps its ingredients back. Nobody is offered the oven for it either way, since the later version can have a reason to wait, and a cake that is baked twice costs more than one that somebody asks about. Every cake is handed over in the end, so that is its one next act.
- **What this version doesn't know of a value goes along in it as `more`,** as in `Work`, `Phase`, `Size`, `Color`, `Look`, `Package`, and a cake's `Flavor`, and is written back with it. A later version can so add a part at the end of a list, or a name to a hash. A screen gets only what this version can draw, such as a color within its range.

Another way lost: the newest stamp wins, with a stamp that is always later than those seen. One device whose clock was a year ahead would then have pushed every device's stamps a year on, and nothing would have told anybody of a value that lost.

**Trap: two devices can give out one order number.** So an order's id is its key, and `label` has a letter after the number of the later one. The letters go by the ids, since the order in which changes arrive differs between devices. Orders of the sample get theirs last, so that an entered order is called the same on a device without them.

**A warning on the order says what lost,** on every device, until somebody enters the field again.

**Undo writes the values from before, where the field still has what the act wrote.** What another act or another device wrote there since stays. So does a field that has another value to settle, since undoing would settle it without a word.

## Who did what

A change has the id of the person who did it, as `by`. The owner's changes have none, so the file of an owner who works alone says nothing of people, and what they did before anybody else came is theirs without a second look.

`Facts` remembers who wrote each value. An order was taken by whoever wrote its `here`, and so was a payment. So nobody keeps that twice, and it stays right through an undo. What each person is called is a thing in the book, a `person`, since the name has to be there after they have left. What somebody calls themselves counts, and what iCloud calls them only until then: CloudKit gave an empty name for somebody who had come in by a link (macOS 27.2.1).

Another way lost: whom CloudKit has as the creator of a record. When the owner shares the bakery anew, their device sends everybody's changes, and all of them would be the owner's.

## Sharing

`Sharing` decides what leaves a device, when, and what becomes of what arrives. It takes any way to share that answers the messages listed above its class. `Cloud`, with CloudKit, is the one that the apps have, and `FakeCloud` the one that the tests have. `ShareBakery` turns how it stands into the words that a screen shows.

- **Each change is a record of its own,** under the change's id, and each photo is one under the digest of what is in it. A change never becomes another, so two devices never write one record differently. The one exception is [a customer who is forgotten](#forgetting-a-customer).
- **What has yet to leave is worked out, and not kept.** It is the journal, less what the `Ledger` says that iCloud has. The program can end between any two steps: a change that iCloud got and the ledger didn't is sent again, and iCloud refuses the double.
- **The ledger is never ahead.** Its line comes after iCloud has the thing, and the engine's state is kept after the journal has all that came before it. The engine never brings again what it brought once. So whatever fails while something arrives stops the sharing, which starts anew from the last state that was kept.
- **The ledger has a checksum of each text.** When somebody is forgotten, the texts differ from what the ledger has, so they leave again by themselves. Of two texts for one change, the one with fewer words wins (`Outbox.with_fewer_words`).
- **iCloud's bakery has a mark,** which goes there before anything else and is another each time that somebody shares the bakery anew. The ledger has the mark that it is about. When the two differ, the device forgets its ledger, fetches everything, and sends what iCloud lacks.
- **Nothing leaves before all that iCloud has is here.** A device whose ledger is gone would otherwise send all of it again.
- **While a bakery is on its way, nobody adds what is about to come with it.** `Standing#to_come` says so, and every empty list goes by that. A device adds nothing by itself then either, so it has no flavor until the first ones arrive. Writing the usual ones meanwhile lost: until the rest is here, somebody would see flavors that the owner has taken away, and each device would add them to the owner's bakery once more.
- **Only a device that lacks the bakery says that it is on its way.** One that iCloud has a change of is catching up, though its ledger is as empty.
- **A device that heard that the bakery was deleted goes on looking for it.** Once the owner shares it from another device, it is there under another mark, and nobody has to say so twice. A bakery there that began apart is still mixed with this one only when they say so.
- **A photo that arrives is kept whatever is in it,** under the name that it came with. A file whose digest isn't its name is a damaged photo, and one that isn't there is still to come. The order says to add a damaged one again.
- **A bakery stays with the account that it was first shared with.** `Sharing` asks whose account it is before the engine starts, and shares nothing with another. A copy that comes back has no ledger, so the next account that it is shared with counts as the first.
- **Two bakeries that began apart become one only when the owner says so.** One that iCloud has some change of is the same bakery, and one where nobody entered anything has nothing to mix.
- **A bakery with nothing entered in it goes nowhere.** Otherwise somebody who looks around on one device would find an empty bakery on the next, in place of the choice of how to begin.
- **What arrives is taken in by portions** (`Portions`), each in a turn of the main thread, so that whoever is at work gets the turns between. The engine waits on its own thread meanwhile, and so gives out no state that is past a portion which failed. A fixed number for each portion lost: one that suits an old iPhone has a Mac tell its screens of changes thousands of times.
- **What this version can't read stops the state from being kept,** and nothing else. A later version of the app then gets it again.
- **A change that makes no sense here isn't in the journal,** where it would keep the bakery from opening for good. `Sense` tries each portion on a small bakery that has only the things in question, and the changes one by one where that raises. A later change can replace one that isn't here, and `Facts` puts them together once it comes.
- **Such a change comes again at each start,** and somebody hears of it once (`Sharing#seen`). After that, only the news in the settings and at the foot of the sidebar says so.
- **Somebody whom such a change forgets is forgotten all the same,** by a change that this device makes.
- **An app that can't share doesn't load CloudKit,** which ends an app that asks for a container without the entitlement. A Mac app reads its entitlements. iOS has no documented way to do that, so there the app goes by its `Info.plist`.

**Whoever asks for what is new hears once** (`ShareBakery#ask_for_news`), since a list that somebody pulled down shows that it waits until then. The sharing answers once what is new is here, and whenever it comes to stand still. CloudKit doesn't have to answer at all, so a screen also gives up after `longest_look`.

**Trap: an engine that syncs by itself takes a lost notification for no news.** With `automaticallySync`, it asked iCloud for changes again only after a notification had come, even when it was told to fetch (macOS 27.2.1). So `Cloud` turns that off, and tells it when to fetch and send.

**A trial has names of its own** (`Trial`): its folder, its preferences, and its zone. `macos.rb` and `ios.rb` read its word from the environment, once, and hand the `Trial` to whatever has a name on the device. An app that is signed for the container otherwise opens the bakery of whoever works at that device, and shares it.

**Trap: iCloud tells a new engine of every zone that was ever deleted.** `Sharing#removed` counts only for a bakery that is known to have been there.

**Trap: nothing tells an engine that a zone was deleted and made again.** It gets the records of the second zone as if they were new ones in the first (macOS 27.2.1). A device that went by its ledger would then keep to itself what the first zone had and the second one lacks, and say that everything is shared. The mark is what tells the zones apart.

**CloudKit's development and production environments are two databases,** and an app that goes from one to the other finds none of what its ledger says. `Sharing` tells that from a bakery that somebody deleted by iCloud's history, which has every zone that was deleted there. So the app shares everything in the second environment, and nobody has to delete a ledger. Apple doesn't document whether an account has the same record name in both. Where it hasn't, the app says that another account has the bakery, and the owner can share it anew from there.

Two other ways lost for a change that makes no sense. Leaving its order out of every list would hide a cake that is due, and this device would take its pickup out of the owner's calendar while the others put it back. Usual values in the empty places would make up a day or a price.

Another way lost: the engine's own list of what is pending, as the only one. A program that ends after the journal has a change, and before the engine's state is kept, would never send it.

### Who is in it

An owner's bakery is one record zone, and CloudKit can share a zone whole, by a `CKShare` that is a record in it. `Invitations` makes and accepts that, and `Roster` reads who is in it. A guest gets the zone in their shared database, where `Cloud` works as in the private one, with the owner's name in the zone's id. So nothing is sent twice, and no change needs to say whom it is for.

`Sharing` hears who is in it as the app opens, and whenever the share changes, and passes that on in its `Standing`. So a screen that shows the people follows the sharing, as the news does.

**The system asks whom to invite, and changes what each may do.** Both apps hand it the `CKShare`, in the way that the system's documentation has for each:

| | Until the owner has invited somebody | After that |
| - | - | - |
| On a Mac | `NSSharingService` with a handler that makes the share | `NSSharingService` with the share |
| On an iPhone and iPad | `UIActivityViewController` with a handler that makes the share | `UICloudSharingController` with the share |

An owner who opens that and changes their mind leaves nothing in iCloud, since the handler runs only once they go on. The options leave out letting in whoever has the link, so an invitation that somebody passes on lets nobody else in.

Two other ways lost:

- **Fields of the app's for an address and for what somebody may do,** with `CKFetchShareParticipantsOperation`. The app would see the addresses of people, and would have to send the invitations.
- **Making the share as the bakery is first shared.** Every owner who works alone would have one.

**Once somebody else is in it, the system's Collaboration button shows that where people work** (`Together`, and what the devices share of it in `Collaborating`). A Mac has it in the toolbar, beside Share, and an iPhone and a narrow window in the bar of **Today**, for as long as the large title is under that. Once somebody scrolls, the title is between the buttons, and would be cut off beside one more (iOS 27.2.1). So the button goes then, and is there again at the top of the list. A wide window of an iPad has it over what is open beside the list, since the bar of the list has no room for it and would lose its title. It is an `SWCollaborationView`, which SharedWithYou has for a Mac, an iPhone, and an iPad alike. The app fills the middle of its popover:

- **The people, as the settings list them.** iCloud has an empty name for some of them, and the app has what they call themselves.
- **One button, which leads to the settings.** The owner reads there what whoever they invite sees, before the system's screen, and a guest finds the way to leave.
- **The view gets the `CKShare` in an `NSItemProvider`** (`Invitations#provide`), so that the system knows whom to write to and to call. Nothing else rests on that. While iCloud doesn't give the share, those ways would be there for nobody. So the app then keeps the system's popover from opening, as its delegate may, and shows the same list in a popover of its own on a Mac, and the page of the settings on an iPhone and iPad.
- **There is another view whenever somebody comes or goes,** since the system takes a share only as the view is made. A popover goes with its view, so while somebody has it open, the app only writes into the list, and makes the other view once it is closed.
- **`Ledger` remembers who is in it,** so the button is there without a network too.

Four other ways lost:

- **`SWCollaborationToolbarItem` and `SWCollaborationBarButtonItem`.** They are for macOS 27.3 and iOS 27.3 and later, and the app is for iOS 26 too.
- **The system's button for managing the share,** in the same popover. It opens the system's screen without what the owner has to read first. And a guest has to leave by the app, which then deletes what they have of the bakery.
- **A button of the app's own, with a popover.** People wouldn't know it from other apps, and it couldn't write to the others or call them.
- **The button in the window of an order too.** What it shows is the bakery's, and the window is about one order.

**Trap: Ruby can't see what a toolbar's item has in it.** `Together` is the delegate of the view there, and the target of a button in the view, so it has weak references alone to these. Otherwise each main window would leave them in memory.

**Trap: the system's button doesn't tell VoiceOver what it is for.** It has no name on a Mac, and is called "Collaborate", without the number, on an iPhone and iPad (macOS, iOS, and iPadOS 27.2.1). So `Together` gives it one.

**Trap: on an iPhone and iPad, the system squeezes a view that is higher than its popover can be.** The rows of a stack view then have no height. So the list is in a scroll view there.

**Trap: a `CKShare` in hand is out of date once somebody accepts it.** iCloud then refuses to save it, with `CKErrorPartialFailure`. Get it anew with `Invitations#share` before you show or change it.

**Trap: the share arrives among the changes,** as a record of a kind that no bakery wrote. `Courier` takes it out. Otherwise the app would say that it needs an update.

### Somebody else's bakery

A folder can have the bakery of another owner. `Membership.json` beside the journal says whose it is, who has this device, and whether they may change it. Everything else in the folder is as an owner's, so changes merge in one way whoever made them.

- **A guest never makes a place for the bakery in iCloud,** and never mixes it with another. Either could bring a bakery back that its owner deleted.
- **Nobody asks a guest how to begin a bakery,** however long iCloud takes to answer. They go into the one that they were let into, and what is in it comes later.
- **It ends for a guest once iCloud answers, and the bakery isn't there.** No answer, and no account, end nothing.
- **What a guest did and couldn't share is taken out of the journal again** when they may only look, or are out. It would otherwise show on their screen as if the bakery had it. `Sharing#lost` has what it was, for telling them.
- **Each bakery has a folder of its own** (`Bakeries`), and one is open at a time. So nothing of one can get into another, and each has its own journal, photos, and ledger. The folders of others' are below the one that belongs to whoever has the device.
- **What a guest had goes as soon as it ends,** the `Membership.json` first. A folder without one is what the end of the program left, and goes at the next start. What to tell them is written down before anything is deleted.
- **A guest can't copy the bakery.** A copy would stay with them after they are out.
- **Whoever leaves of their own accord has it deleted by `OpenBakery#leave`,** once iCloud has let them out. Without a network they are still in it, and the app says so, since the others would go on seeing them there. The sync engine of the device that they left from said nothing of it for 20 seconds, with a fetch every 8 (iPadOS 27.2.1). One whose owner takes them out hears it with the next fetch.
- **The bakery's name comes from its book.** The title that the owner's `CKShare` has was missing from the share that a guest gets by accepting.
- **`Records#write` refuses a change by somebody who may only look,** in the way of a change that couldn't be saved. This catches what a screen forgot, and a right that was taken away while somebody was typing.
- **A screen turns off what would change something,** by `ViewModels::AtWork#may_change`, and says why with its `why_not`. The view models of an order have it built in: `editable?`, `hindrance`, and `payable?` turn the same controls off as for an order that was canceled. An empty list (`Nothing`) then doesn't say what to do first.
- **On a Mac, `MacMenusPresenter::CHANGES` has every action that changes the bakery.** The menus, the toolbar, the buttons beside a list, Return, and a double click ask `Desk#allows?` about it. A new command that changes something belongs there.
- **On an iPhone, a page of the settings makes its rows as for the owner,** and `to_look_at` then turns the fields off and leaves out what adds or takes away something. So a new row there needs nothing more.
- **An invitation that starts the app comes before the question of how to begin a bakery.** Whoever was only ever invited has none of theirs, and is asked once they go to it.

## Reminders

The system shows a notification at its time whether or not the app runs, so it has the notification beforehand, and it can be wrong by then. `RemindStaff` works out from the orders what there is to say, after each change, whoever made it, and hands all of that to `Notifications`, which asks the system what it has and puts right what differs.

- **Nothing remembers what the system was told.** So the next look puts right whatever went wrong before it: the program ended between two steps, or somebody took the permission away and gave it back.
- **A reminder's `id` has a digest of its time and its text,** so two are the same when they say the same. A cake with another flavor is another text, and the notification of the one before goes, also from the screen.
- **What can stay on the screen is worked out too.** The clock says when a cake is done, and `Work#at` has it decorated from then on. The book still has it in the oven (`Orders#in_oven?`) until somebody says that it is out, or moves the order on. The notification stays for as long, and for a day at most.
- **A cake is due at a moment, and a pickup by the clock on the wall,** [as the book has them](#what-is-worked-out-and-what-is-kept). So the trigger of the one has a time zone, and that of the other has none.
- **An answer is an act like any other.** It goes through `AnswerForCake`, can be undone, and reaches the other devices. One that comes after the order went on changes nothing.
- **While somebody is at work in the app, the system shows nothing,** as the Human Interface Guidelines have it, and hands the notification to the app. `RemindStaff#due` has what to tell then, and leaves out what is no longer so, by the same `reminders` that the system gets. `DuePanel` on a Mac and `DueBanner` on an iPhone show it over whatever is open, and neither takes the keyboard. An alert lost, since it does. On an iPhone, the screens make room for the banner, by their safe area, so it covers nothing. Held sideways with a keyboard, there is no such room, and it covers the title of a sheet.
- **What somebody can say of a cake is in one place,** `AnswerForCake::ANSWERS`, for the notification, for the app's own words, and for the menu of an order. So whoever put a notification away finds it there, until somebody says that the cake is out.
- **What somebody chose stays when they refuse the permission.** The switch shows as off, since they hear of nothing, and it turns on once they allow notifications in the settings of the device.
- **Until a bakery is open, `RemindStaff` tells the system nothing.** The app would otherwise take away, as it starts, the notification that somebody started it by.
- **It is told of the bakery by `OpenBakery`,** which knows when one is open, and when a guest is out of one. The screens have no part in that, so it holds where an app has none.

Five other ways lost:

- **Each act tells the system what it changes.** An undo, a change from another device, a customer who is forgotten, and an act that somebody adds next year would each have to think of it, and one that doesn't leaves a wrong notification that nobody can see coming.
- **A list of what the system was told,** kept in a file or in the book. It would be wrong whenever the program ends between the two, or somebody clears a notification.
- **Taking all of them back after each change, and handing them over again.** What is on the screen would go and come back, with its sound.
- **A silent notification, or a task in the background, that looks at the time.** The system decides when to run the app for these, and can leave it out, so a cake would burn.
- **Notifications that iCloud sends.** It can say that something changed, and not that 35 minutes have gone by. It takes a network.

**An app that is closed can't take back what it announced.** iOS starts it for a change in iCloud, as soon as it decides to, and not after somebody has swiped it away. No page of Apple's says that macOS starts one that somebody quit. A notification service extension, which can change a notification before it shows, gets only those that a server sent.

**On an iPhone, the app has one `Opening` for as long as it runs** (`IOS.bakery`), and not one for each window. iOS can start the app without a window for an answer that somebody gives on the locked screen, and `IOS.open_unseen` then opens the bakery. A window that comes later goes on with the same one, since two can't have the journal open.

**Trap: a program with no app around it ends as it asks for the center of its notifications.** The exception that UserNotifications throws passes through libdispatch, so nothing can rescue it (macOS 27.2.1). `MacOS.reminders` looks for the app's identifier first.

**Trap: macOS asks nobody about an app that isn't signed.** It answers the question with `UNErrorCodeNotificationsNotAllowed` at once (macOS 27.2.1). The settings then say so.

## Calendars

An event tells the cake in the words of a notification (`Words.to_find`), since others read a calendar as they read a locked screen. Its URL is the app's mark (`CalendarMark`), which stays with the event in whatever calendar it is. A screen gets the URL with the event, and hands back a link that somebody chose without reading it.

**All pickups are a mirror of the book, as reminders are.** `KeepPickups` has `MirrorPickups` read the app's events from the device's calendars, and put right what differs, after each change of the calendars, and after each change of the bakery that changes what goes into them (`MirrorPickups.says`). A search of years of calendars can take long, and EventKit's is synchronous, so `PickupCalendars` runs it on another thread, as Apple's page on it says to. Nothing remembers what was written, so whatever went wrong before, or somebody changed by hand, is put right by the next look. What a device remembers is only which calendar it has for which choice.

**Which calendar it is stays out of the book,** since guests get the book, and the name of an account can be an address. The book has whether it is on, and an id of the choice with those before it. Each event's URL carries the id of the choice that it was put there for:

- A device with no calendar for the book's id goes by the events that carry it, and otherwise adds nothing.
- Events of an earlier id move to the chosen calendar.
- Events of an id that a device has never heard of are left alone, and keep their order from getting a second. Events can sync before the book, so they can be of a later choice.

**Which of two events of one order stays is read in the events alone** (`MirrorPickups#rank`), since a calendar of Exchange gives an iPhone and a Mac other identifiers for one event, and two devices that went by those would each take away what the other kept, for good. So each event that the app keeps has an id of its own in its URL. Two that somebody added have none, and where nothing tells them apart, they get ids first, and one goes at a later look.

**A move that the store refuses is made another way.** Apple says nowhere whether an event can go to a calendar of another account. So `PickupCalendars` tries, and where the store refuses, makes the event anew there with what somebody added, and takes the old one away only once the new one is saved. Where that stops halfway, a later look finds both, and keeps the one of the choice. Whoever was invited to an event, and how it repeats, can't be had that way, so such an event stays where it is.

Four other ways lost:

- **The calendar's name in the book,** which every guest would get.
- **The newest event says which calendar.** A choice made while no pickup was to come leaves no event, and an older choice would come back.
- **`NSUbiquitousKeyValueStore`, or a record of the owner's in CloudKit outside the shared zone.** The first takes another entitlement, and the second another way to sync, each for that one case.
- **A record of what was written,** which a device would need to leave alone what somebody changed by hand. A pickup would then show at a wrong time until its order next changed.

`PickupCalendars` takes its `EKEventStore` from whoever makes it, so `pickup_calendars_test.rb` runs it against one that stands in. No test makes a real one.

**The pickup of one order goes through the system,** so the app doesn't ask for leave, and can't see a calendar. On an iPhone and iPad, `PickupEditing` presents EventKit's editor. AppKit has no such screen, so on a Mac `PickupFile` writes a file of one event and has the calendar app open it.

`CalendarFile` writes that file, as RFC 5545 has it. The `icalendar` gem lost: the app runs with no gem but what Step needs, that one brings three more along, and one event takes only the marking of a few characters and the folding of long lines. Write-only access to EventKit lost too: it asks for leave, and a Mac would still have no screen of the system's to change the event in.

**Trap: EventKit searches four years at the most at once,** and gives the first four years of a longer search without a word. `PickupCalendars` searches in parts.

**Trap: deleting a calendar deletes what is in it.** The app deletes the one that it made only once a search of every year from 1970 to 2100 finds no event there.

## The system's search

`KeepSearch` mirrors the book into the search of one device, as reminders and calendars are mirrors. `SearchEntries` says what a result of each order, customer, and showpiece is, and `Spotlight` puts it into a named index of Core Spotlight's. A *domain* is what the results of one bakery have in common, `own` for the one that belongs to whoever has the device. A `SearchPart` is what of one domain is yet to be looked at.

**The pages of the help are a part of their own,** with the domain `help`, whose results `HelpEntries` has. They belong to no bakery, so `KeepSearch` gets them as the app starts, and they stay whichever is open. A page is compared by a digest as an order is, so an update sends those with other words, and takes out those that the app has no more. Somebody can choose one while the app asks how to begin a bakery, so whoever shows the help listens by `when_help_chosen`, apart from the screens of the bakery.

**Each result has a rank,** since Core Spotlight takes one from 0 to 100 to tell an app's results apart. An order's goes by the date of its pickup, a customer comes before their orders, a showpiece after all orders, and a page of the help last.

- **The app never asks the search what it has.** `SearchRecord` is a file that has each identifier with a digest of what was sent. It is in the folder of the owner's bakery, outside all of that bakery's own files, so it lasts when a guest's folder goes, and no copy has it. That is what takes away what a bakery left, also while no bakery is open.
- **An identifier is in the record before it is in the search,** and only that step waits for the drive. An app that ends between the two sends again, and never leaves a result that it doesn't know of.
- **A token in the index tells when the device lost it all.** The record has the same token. When the two differ, the app clears the index and sends everything anew.
- **All of the work goes in portions,** one in a turn of the main thread, with one batch on its way: reading the record, comparing, and sending. With 22,500 results, comparing all in one turn took 50 ms, and writing the record whole took 20 (Linux, Ruby 4.1.0). The record is a file that is only added to, with a line for each time, so it is written anew only when most of it no longer holds.
- **After a change, only what it touched is looked at** (`Bell#watch_things`). All is compared as a bakery opens, and whenever anything can be another.

**Trap: the app can come to the front before the bakery opens,** as while it says that an update takes a while. `KeepSearch` hears of the device's bakeries as one opens, so until then it does nothing. It would take each bakery out as one that is gone.

**Trap: the device removes an item without an `expirationDate`** after a while, so an order of ten years ago would go.

**Trap: only a named index keeps a token and takes a protection class.** `NSFileProtectionComplete` keeps the system from reading it while the device is locked. An app can't write it then either, so what it couldn't send goes at the next look.

**A trial is in the search beside the bakery that somebody works with.** Its domains and identifiers have its word before them, and it takes out its bakeries by their domains. It never takes out everything, since Apple doesn't say whether that leaves what an index of another name put there.

**Trap: a program with no app around it must not make an index.** What it put there would be Ruby's, and choosing a result would open nothing. `MacOS.search` looks for the app's identifier first. A test that runs the app with an identifier gives it a `KeepSearch` without an index.

Four other ways lost:

- **Each act tells the search,** for the reasons under [Reminders](#reminders).
- **Every item sent anew at each opening,** with no record. Results would be gone meanwhile, each time.
- **A thumbnail by the URL of the photo.** A photo that a customer brought can have people in it, so a result shows the drawing.
- **One record that is written whole.** It takes longer with each year of orders.

No app extension puts back what the device loses while the app doesn't run, since an extension can't run Ruby.

## Undo

Every use case goes through `Acts`, which writes one change and tells the `history` how to undo it. [What an undo leaves alone](#two-devices) is up to `Book`. `undo_test.rb` does each act, undoes it, does it again, and compares all that a screen can show. A new act belongs there.

**What somebody does in one drag is one step to undo,** though a panel for colors or a slider on a Mac has the app change the bakery for each place that the pointer goes over. `Press` says which press of the pointer a change belongs to, and `UndoHistory` puts together what undoes the changes of one press. Undoing them is then one change to the bakery. Another way lost: a group of the undo manager's around the drag. Undoing that writes as many changes as the drag did, one after another.

The Undo menu item says what it undoes, by the name that the use case gives. `Desk` selects the order that an undo changed, so that somebody sees the result.

## How a command finds its order

A menu item, a toolbar item, and a button that isn't for one place only have no target. AppKit then asks whatever has the keyboard, the views around it, the window, the window's delegate, and at last the application's delegate. That is how one **Mark as Paid** is for the order whose window is in front:

- **A room or a view** answers what is for the thing selected in it, such as **Count Shelf** in the pantry. The keyboard can be in the sidebar meanwhile, so `Parts` leads AppKit on to the room that shows.
- **`OrderWindow` and `MainWindow`** answer what is for an order. Both are `OrderCommands`, which knows its order as `order`: the window's, or the selected one.
- **`Office`** answers what is for neither.

The same objects say whether an item is on, and what it is called. A context menu hides what doesn't apply (`OnlyWhatApplies`), where the menu bar dims it, as the Human Interface Guidelines say.

Another way lost: a target for each button and item. Each part of the office would then have to know the others, and an order window its own copy of every command.

## The Mac's screens

- **A list is a `ThingTable`,** whatever is in it. So a shelf, a customer, and an order are selected, opened by Return or a double click, and asked for their menu in one way, and an empty list says what to do. An `OrderTable` is one whose selected order is the same in every room.
- **What stands beside a list is about what is selected there.** `Inspector` has the form of an order for the rooms that have orders, and for every other room its card, which shows an `About` from a use case.
- **The selected order is one for all rooms, and shows only where it is in the list.** `Desk#selected` is `nil` in a room without it, so no command is for an order that nobody sees. A change can take an order from the list while somebody is at work on it, as another day of pickup does in **Today**. Then it stays beside the list until they go elsewhere.
- **The orders that take an ingredient are a list that stands by itself** (`Takers`), in a popover until somebody drags it off or asks for a window in a menu. AppKit moves the controller from the popover into the window that it makes, and `NSPopover.h` recommends that over a window of the app's. No message takes a popover off, so for the menu, `Takers` puts itself into a panel. `Office#takers` has each list, by its ingredient, so asking again finds the one that is there. What is selected in it isn't the office's selected order, and `TakerCommands` answers for it, where the keyboard is, before AppKit gets to the office's window.
- **What somebody has to see of the sharing is at the top of the middle too,** since the Human Interface Guidelines warn that the foot of a sidebar is often off the screen.
- **An alert whose first choice is Cancel has no button for Return,** as the guidelines say for what nobody can undo (`ASK`).
- **A room that doesn't show hears of a change as somebody goes in** (`Desk#watch_from`). Otherwise each change would fill every list that there is, which takes longer than an act may with years of orders. Until then, its table has what it showed last. The tabs of an order's form go by the same rule.
- **A table writes what is new into the cells that it has** (`ThingTable#show_rows`). `reloadData` makes each cell of the rows that show anew, 150 or so, and took most of the time that an act on an order did. A list with nothing in it hides its rows behind the words that say so, and keeps them, so that they are there again at the end of a search. The oven's doesn't, since AppKit drops nothing on a hidden view. Another way lost: a cell that draws its text by itself, with no label in it. In Objective-C, a list fills with a third of the work so. In Ruby, each cell's drawing is a call into Ruby and several back, and that took more work than the label.
- **What nobody sees at first isn't made as the office opens.** A sheet is made, and its file loaded, once somebody asks for it. The other tabs of a form, the rooms, the rules of a search, and the settings follow once the office shows, or at once for somebody who asks sooner. Each class of AppKit's that the app makes a Ruby class of takes some milliseconds, so files whose classes only these have are loaded with them.
- **What follows then is made ahead** (`Ahead`), a piece in each turn, and so are the next window of an order and that of a new order. AppKit takes 0.1 to 0.2 s to make a window with a toolbar, a split view, and tabs, whatever is in it, and as long for a room. Nothing else can happen meanwhile, so a piece is made only while nobody has touched the keyboard or the pointer of the Mac for half a second. Whoever is about to click has just moved the pointer. Somebody can click just then all the same, so a window has `parts`: the controls of its first tab, the form around these, and the window with both. Each pane of the settings is one too, and so are the files of the sheets. Whoever asks for the `window` in between gets it whole. Smaller parts aren't to be had, since AppKit asks for a view with all that is in it. So an `OrderWindow` can be there before it has an order, and `Drafting` begins another order in the place of the one that it began with. Until then, an `OrderWindow` hears of no change to the bakery.
- **A window goes once somebody has closed it, though what is in it leads back to it,** as the target of a button does. Step follows a view to the window that it is in, and lets Ruby decide. Where nothing leads there, a window would stay with all that it has until the app ends. So a color well is made by `new`, and not by `colorWellWithStyle:`; a toolbar gets a search field that the app made; a pane of the settings has a controller of a Ruby class; and the target of a menu's items has a weak reference (`PaymentChoices`). `macos_windows_test.rb` closes each kind of window. Another way lost: taking each window apart as it closes, which takes a list of AppKit's views, and what each of them holds.
- **The menu of customers in an order's form asks for the names that it shows** (`Regulars`). A combo box that has them all gets thousands of names from Ruby for each form.
- **A form shows and changes the `form` of a subject.** For an order in the book, that is an `OrderForm`, which writes each change at once. For a new one it is a `Draft`, which answers the same messages and writes nothing before somebody takes the order. `Drafting` gives it an undo manager of its own. So the form can't tell them apart, and the Edit menu of the office never has a step of an order that isn't taken.
- **The field for a message has an editor of its own** (`MessageEditor`), which its cell gives, so no window has to know of it. The panels for fonts and colors speak to that, and it hands each look to the form at once, as an act. The field shows the looks in the system's font and one size, on the color of the icing. Another way lost: letting `NSTextView` change its text and reading the looks from that. Its sizes are points, and a font without bold letters would lose the wish for them.
- **Command-B makes letters bold only while somebody writes a message.** Elsewhere in the office it puts the next cake into the oven, so the Format menu doesn't show the key.
- **A sheet is for what counts only as a whole,** such as a delivery or a recipe, and is one act to undo. A recipe's opens with the lines that show, and gets the others in the turns after that, since AppKit takes some 10 ms for each. What a recipe takes that the pantry lacks is written on its line, since Apple's guidelines ask for one sheet at a time. Whatever can count by itself, such as a tier, is in the form, with no button to keep it.
- **What the office can't make ahead waits for somebody to ask.** A window for a new order begins with a flavor of the bakery's, which one that lost them, or a guest's that has yet to arrive, doesn't have. `ViewModels::AtWork#missing` says so for each way to begin a cake, on every device, and a cake like another needs none.
- **An `Entry` keeps a control and what it shows alike.** A text field tells its target when somebody leaves it, also when they typed nothing. `Entry` writes only a text that somebody changed. Otherwise the field for the tiers would undo what the stepper beside it did.

## The iPhone's screens

`Counter` has the `House`, and every screen gets it. `Tabs` is the way from any screen to an order or a sheet. After each change it has every screen that somebody has open show the bakery again, and finds them through UIKit's controllers. So no screen watches the bakery, which would keep one that somebody has left.

A `ListScreen` that nobody sees waits with that until somebody comes back to it. With ten years of orders, an act took 220 to 280 ms on an iPhone when every list was filled again. The list that shows fills only the rows whose order shows something else (`OrderRows#show`), and an act takes 60 to 100 ms.

**The screens of the other tabs are made half a second after the bakery has opened** (`Tabs#get_ready`), one at a time. Somebody who went to a tab for the first time waited up to 0.2 s, most of it for UIKit to make the views. The first order that somebody opened took some 0.05 s more than the next, so an order and the customers are made then too, and go again. Making them as the app opens lost, since the app has to be of use within two seconds.

- **An order is the same thing in every list.** `OrderRows` makes the rows and `OrderActions` has what somebody can do with an order, so Today, Calendar, and Search differ only in which orders they show.
- **The orders that take an ingredient are a list of orders** (`TakersScreen`), made by `OrderRows` like the others, so each has the same swipes, menu, and drag. Its rows also say the day of pickup and what each takes. An order opens on top of it, and not by `Tabs#open`, which would put it in the list's place beside the pantry, so going back leads to the next order. A long press on a shelf offers the list, and so does a row of the sheet, since nobody finds a menu that they have to guess at. The row is first, since the keys cover the foot of the sheet. The list goes into the sheet's navigation controller, so the fields are as somebody left them. A shelf beside the pantry lists the orders already, and a tap on one leads to it.
- **An order is for reading, and a sheet is for changing it.** A `DraftSheet` has a form that writes nothing before somebody is done, so that leaving it leaves nothing behind. An order, a customer, and a showpiece each have such a form, and `DraftFields` that show it.
- **What somebody checks a number by stands above the keys while they type** (`LineAboveKeys`), since the keyboard covers the foot of a sheet in large text, and on an iPhone held sideways in any size. It is the input accessory view of the fields. `ShelfSheet` has there what the shelf will have, and nothing under the fields meanwhile, so it is in one place. Its text grows as far as leaves room for the field, since uncapped it is 263 points high on an iPhone, which can leave none. An order's sheet puts the warnings of the section where somebody types there too, once the keys cover them under it, rather than scroll to them, which takes the field from them. The fields for amounts and sizes have no suggestions of words, whose row an iPhone held sideways can't spare.
- **Somebody types the message on the cake in a `UITextView`** (`CakeWriting`), which lies where the icing for it is and brings the system's keyboard, selection, dictation, and VoiceOver. The picture under it leaves the message out. Another way lost: a view of the bakery's own with `UITextInput`, which would do again what the text view does.
- **What takes another cake is a section of its own in a sheet,** and what only decorates one is the next. The warning that a cake has to be baked anew stands under the first, so it moves none of the controls that bring it. A note in the row of the control lost, since the row grows and a stepper moves from under the finger.
- **`LetterFormat` presents the system's format panel itself,** and hands each choice to the draft. The text view could present it too, and would then change its own text, which has sizes in points. The panel has styles of the bakery's in place of the component for the attributes of a font, which offers to strike letters through. UIKit marks one style at a time, so each adds to those that the words have, and the mark is on the one that somebody chose last. A style for each way to combine them lost, since an iPhone's row has room for four, and nothing there hints at more.
- **Held sideways, the panel's sheet is 0.6 of the height that a sheet can have,** attached to the bottom edge, or it would take the whole screen. With less, its title is drawn over its styles (iOS 27.2.1). That leaves less room under the title than the line of a message has on a cake of five tiers, so the cake is drawn smaller until the panel is closed, and only as much as the line needs, and the sheet is scrolled to have it there, also after a turn of the phone. Leaving the cake its size lost, since the panel then covered the ends of letters, and an underline that somebody had just chosen. The keyboard leaves as little, and `MessageInSight` treats the two alike. It also puts the sheet back once somebody is done, since UIKit leaves it where it scrolled it for the keyboard. The bar above the keyboard has no room there, so **Format…** comes first in the menu of the text, which is the one way for a finger.
- **The five largest sizes of text have a layout of their own,** since nothing fits beside a name in letters of 53 points on an iPhone. A row has its control under its title, a list of orders has neither pictures nor buttons, and the day is under the month in any position. `Kit.large_text?` tells whether somebody chose one of these sizes.
- **A screen whose thing is gone goes back by itself,** as an order's does once somebody undid taking it. On an iPad, the room beside the list says that nothing is open (`Screen#leave`).
- **The bar above the tabs leads to the oven, and an iPad always has it.** An iPhone has it only while something bakes, and not sideways, so Today has a button there. A button on an iPad too lost: the list's title shares its line with the buttons there, and larger text had UIKit take away the title, and the line under it that says how the sharing stands.
- **`Beside` puts a list beside what somebody opened from it, such as an order or a shelf, where there is room.** A narrow window, and an iPhone, goes from one to the other in the same tab.

**The screens of a bakery let go of it once another takes its place** (`Tabs#let_go`), as after a copy came back. UIKit goes on holding some blocks, such as that of each `UITab`, for as long as the app runs. A block holds every variable of the method that made it, and `self`. So one that UIKit gets is made in a method that has neither a screen nor an order at hand, as `OrderRows#advancing` is, and `Counter#let_go` empties what is left. A `UITab` can stay as long, with the screen that its block gave, also one that nobody has been to. UIKit loads the view of such a screen whenever it likes, and the message for that finds no instance variables. So `Tabs#let_go` empties what is in each tab.

`iphone_names_test.rb` compares each class, constant, and message of UIKit's in these files with the headers, since only an app has UIKit. It can't tell whether an object has the method that it is sent, or how a screen looks.

## What moves

Somebody who turned on Reduce Motion sees no movement that the app adds. **The app's movement is what it asks to have animated as something on a screen changes,** such as rows that go to new places, or a switch that the app sets. A screen that comes or goes, and whatever follows a finger, is the system's, and the app leaves it as it is.

- **One method on each system says whether the app may move something,** `Kit.motion?` on an iPhone and iPad, and `Build.motion?` on a Mac. Ask it at the moment of the movement, since somebody can turn the setting on while the app runs. A test stands in for the setting there.
- **The app turns its own animations off, and doesn't count on the system to,** since no page of Apple's was found that says which ones UIKit or AppKit adapts.
- **A spinner for a wait whose end nobody knows stays,** as for a photo that another device has yet to share. Apple's guidelines ("Progress indicators") ask to keep one moving, since one that stands still looks like an app that hangs. The oven's timer is no such wait: its text counts down, so its spinner is left out altogether.
- **The calendar asks to have the chosen day animated, with Reduce Motion too.** That fades a color and moves nothing (iOS 27.2.1).

## What is remembered

`Memory` has the settings in a file of the bakery's, through a suite of `NSUserDefaults`. AppKit writes the frames of windows, the columns, and the toolbars into the defaults of the program that runs, and without an app around it, that is Ruby's, which every Ruby program shares. So each name there starts with the bakery's identifier. An app of its own has one file for both, and the first time it takes along what AppKit wrote for the clone. The tests give the office a `Forgetful` in its place, so that a run leaves nothing in the preferences of whoever runs it.

## The log

`Log`, in `devices/log.rb`, writes to Apple's unified log by `Step.os_log`, under the subsystem `com.setdef.step.example.bakery`. Whoever has the device can read that log, and an owner may hand it to somebody. So a text is private unless the code that writes it says `public:`, and a customer's name can't get there by oversight.

- **An exception has its class and its lines, and its message is private,** since a message can have what somebody entered. A line has the file from its last `lib` folder on, or the file's name alone. The path before that has the name of whoever's account it is.
- **`main.rb` calls `Log.watch` before it loads the app.** From then on, an exception that ends the app is there, and so is one that nobody rescued, after which the app goes on. A crash of the process isn't: macOS and iOS write a report of that.
- **`OpenBakery` hears of the log as `log`,** and tells it of whatever keeps the bakery from opening. So the use cases know nothing of Apple's.
- **What stops the sharing goes there too, and not to standard error.** Its message can have what somebody entered on another device.

The log has room for some 1,000 bytes in an entry, so an exception takes several: one for itself, and one for each eight lines.

Two other ways lost. A file of the app's would need somebody to find it, and to delete what is old. Standard error is lost for an app that the Finder or the Home Screen opened.

## The help

Somebody who works at the bakery gets help that is written once, in Markdown, in `docs/`. `help/make.rb` makes of it what each device is to show, in `lib/screens/help/`, with a folder of pages each for a Mac, an iPhone, and an iPad. An app without pages doesn't offer a help anywhere.

**To change the help,** edit the Markdown, and then run this, which says what is wrong with the suite, by its file and line, or makes the files. Commit them with the Markdown:

```sh
bundle exec rake help
```

**A page** is a file in `docs/tutorials/`, `docs/how-to/`, `docs/reference/`, or `docs/explanation/`, which are [Diátaxis's](https://diataxis.fr/) four kinds. It begins with its title, as `# Take an order`. `docs/README.md` has the contents, whose title is the name of the help, and a link to every page. A link has the path of the Markdown file and, for a heading, the name that GitHub gives it: `../reference/order.md#its-stages`.

**A picture** is a file anywhere below `docs/`, such as in `docs/pictures/`. A page shows it with `![An order, with its cake](../pictures/order.png)`, whose words are what VoiceOver says.

**Whatever is for some of the devices says so in words that GitHub shows too,** and that the reader on the device doesn't get:

- What differs is folded up, once for each device. A reader on GitHub opens what is for theirs, and one in the app gets those steps alone, with nothing to open. Leave an empty line around each `</details>` and after each `<summary>`, or GitHub takes the Markdown for text:

  ```markdown
  1. Begin an order:

     <details>
     <summary>On a Mac</summary>

     Choose **File > New Order**.

     </details>

     <details>
     <summary>On an iPhone or iPad</summary>

     On **Today**, tap the plus sign.

     </details>
  ```

- A paragraph, or a whole step, can be folded up so by itself. It is then left out for the other devices, and the steps after it get other numbers.
- A heading that ends with the device, as `## Print the plan on a Mac`, takes all below it along, until the next heading of its level. A title that ends so makes the page one for that device. In the contents, the device comes after the link, as `[Print the plan](how-to/print-the-plan.md) on a Mac`.

A heading with nothing left under it on a device goes too.

**Some screens lead to a page,** such as the one that says that the bakery can't open. `ViewModels::Help::ABOUT` has the names of these pages, and a `Notice` or a `Question` says which is about it, so both apps lead to the same one. `help_test.rb` fails when the suite lacks one of them.

`help_test.rb` fails when what was made isn't what the suite says now, and for each of these: a link, a heading, or a picture that isn't there on one of the devices; a picture without words, or that no page shows; a page that isn't in the contents or that no device has; a device that is misspelled; any HTML but what folds steps up; and GitHub's alerts, for which `> **Warning:**` stands in. A device for which the suite has no page gets no files, so an app can tell that it has no help to show.

- **`docs/` has no pictures of the screens.** Each would have to be there for each device, in light and in dark, and no check would fail once a screen changes. The steps have the words that the screens show in their place, which a reader can look for and VoiceOver says.
- **What is so in some packaged apps alone,** such as **Contacts** on a Mac, the pages say as what a reader sees or doesn't.
- **What is made is committed,** so an app has it from a clone and in a package, and neither whoever runs the app nor an iPhone needs a gem to read Markdown.
- **Each device has files of its own.** Pages that hide the others' steps lost, since a search would still find them.
- **`markly` reads the Markdown,** with GitHub's own parser. It also curves the quotes, which are straight in the Markdown. RDoc, which comes with Ruby, gives a link or a bold word as text in marks of its own. `commonmarker` has to be compiled with Rust on the Ruby that the project uses. `kramdown` reads another Markdown than GitHub does.

### How somebody finds a page

Beside the pages, each device has a `pages.json` with their titles and texts. `ReadHelp` searches that, in one way on all devices. It goes by how a word begins, so that "shelves" finds a page about a shelf, and puts a page whose title has the words before one that only speaks of them.

On a Mac, `HelpWindow` is the way to the help, and `HelpReader` what is in its window: one `WKWebView` with the history of the pages, and over it a list of what a search found.

- **The window is a panel that `worksWhenModal`** (`HelpPanel`). While an alert waits, AppKit gives a click on a link and the keys that scroll to such a panel alone, and turns off each item of the menu bar whose target is anything else. So the Help menu has the panel as its target.
- **The panel is made after the app has opened, and before an alert that offers the help.** Making it takes some 45 ms of CPU time. The Help menu then took 6 ms as the app opened, where the Help Book took 12 (macOS 27.2.1, five runs each).
- **The search in the Help menu gets its results from `ReadHelp`,** by `registerUserInterfaceItemSearchHandler:`. AppKit asks `HelpWindow` on a thread of its own.
- **WebKit shows only files of the help.** `HelpReader` refuses it all else, and hands a link that leads out to the browser.
- **The web view stays hidden until its first page is there.** The window has the color of a page meanwhile. So nobody sees a white one at night.
- **The office's commands mean the help while it has the keyboard:** Find, Zoom, and Print. `HelpPanel` answers the same actions, so the menu bar has one item for each key.
- **Finding words on a page has a bar of the app's** (`FindBar`), since `WKWebView` doesn't answer `performTextFinderAction:` (macOS 27.2.1).

On an iPhone and iPad, `Helping` shows the pages, each in a `WKWebView` of its own (`HelpPage`), in a navigation controller that stays while the help is closed. So the way back is the one that every other screen has, and somebody finds the page where they left it.

- **The help has a `UIWindow` of its own.** What is under it stays as it is, whatever that is: a sheet with an order that somebody fills in, or a question that waits. The screens of the bakery don't know of it, and nobody has to find the screen in front to present it on.
- **Where there is room, that window is beside the bakery's, which gets narrower.** So the bakery's sheets keep to what is left, and somebody can follow the steps while they do them. `Helping#fit` looks again when iOS says that the scene has another size.
- **What is due shows over the help too** (`DueBanner`), so it goes from one window to the other as the help opens or closes.
- **WebKit is loaded as somebody opens the help,** and not as the app opens. That goes for a Mac too.

Seven other ways lost:

- **On a Mac, a Help Book,** which macOS's help app shows. `CFBundleHelpBookFolder` and `CFBundleHelpBookName` are documented, and with these alone, no page of the book opened and `findString:inBook:` didn't find it, though `registerBooksInBundle:` said yes. With `HPDBookType`, `HPDBookTitle`, and `HPDBookAccessPath`, which only an archived guide describes, the search found the book, and 0 of 8 requests for a page showed it (macOS 27.2.1, an app in Objective-C, in a session without a display). In earlier trials some did, and others showed the page from before.
- **On a Mac, a window that is no panel.** While an alert waits, it takes neither a click on a link nor the keys that scroll.
- **On a Mac, `NSTextView`.** It has no style sheet as the pages on an iPhone have it, so the pages would be made twice.
- **On a Mac, the browser.** The help would leave the app, with its search and its place beside the work.
- **On an iPad, another scene.** Whoever packages the app would have to allow several, and an iPad that shows one app on the whole screen would put one in the place of the other.
- **On an iPad, the help as a column of the bakery's screens.** UIKit puts a sheet over all of a window, so an order that somebody fills in would cover the steps, or dim them.
- **On an iPhone and iPad, one web view for all pages.** Its way back is a second one beside that of the screen.

**Trap: the print operation of a `WKWebView` has a view without a size,** and prints nothing before somebody gives it one.

**Trap: WebKit goes by the size of text that the app has,** and not by the traits of a view. A `traitOverrides` in a test changes the bars around a page, and not the page (iOS 27.2.1).

## Traps

- **iOS gives `nil` for some of what UIKit's headers call nonnull,** such as `URLContexts` as the app opens without a link (iOS 27.2.1).
- **Ruby takes a file for US-ASCII in an app that the Finder or the Home Screen opened,** which has no locale. Say the encoding wherever the app reads a text, as `Membership.in` does. A test from a terminal doesn't show it.
- **A text view that nobody can edit tells its delegate all the same that somebody left it.** So `CustomerFields` writes the notes only while they can be edited.
- **UIKit drops an alert as the window gets another root view controller.** `Opening` in `screens/ios/` keeps what somebody has yet to hear until the bakery's screens are there.
- **A meter takes clicks from what it is on.** An `NSLevelIndicator` answers `editable?` with `false`, and takes a click all the same. `Meter` isn't there for the pointer, so the row or the day gets the click.
- **The window that AppKit makes of a popover stays a child of the one that it came from,** and goes along when that is closed or minimized, with no word to the popover's delegate (macOS 27.2.1). `Takers` takes it out as it is dragged off. That window asks nobody for an undo manager either, so `TakerCommands` answers Undo there.
- **A table keeps every press of the pointer,** so a popover that is all table can't be dragged off. `Takers` has a line above its rows.
- **A print operation that saves a PDF waits for macOS to set the file's tags,** on the main thread. On macOS 27.2.1 that once took so long that macOS reported the app as hung. `Paper` has the view draw the PDF, and writes the file itself.
- **A delegate's methods that share the first part of their name are one Ruby method,** with a keyword for each later part. Give one whose argument can be `nil` another default, as `outline_view` does for the top of the outline.
- **A delegate's method can hide a property of a controller.** `tableView:numberOfRowsInSection:` and the property `tableView` are both `table_view` in Ruby, so on the iPhone each delegate is an object of its own.
- **A block that UIKit has keeps every variable of the method that made it, and `self`, and Ruby can't see that cycle.** So a button stays, with all that its block leads to, when that was made where the button is a variable, and so does a menu, or a question, whose choice was. Make such a block in a method that has none of them, as `Kit.undoing` is. The block that a `Field` is given can be made anywhere, since UIKit gets one with a weak reference to the `Field`. A sheet has its fields `let_go` as somebody closes it, and a screen's buttons get their blocks from another object, as `OrderMenu` is, which has a weak reference to the screen. `test_nothing_piles_up_of_what_somebody_uses_all_day` finds what stays.
- **UIKit never lets go of a `UIStepper`,** nor of what its block leads to, in a program in Objective-C alone either (iPadOS 27.2.1). The settings have five, which took nearly a megabyte each time that somebody opened them. So a sheet gives them back as somebody closes it, and the next one takes them (`Steppers`).
- **UIKit tells a screen of another text size before the views in it have that size.** A screen shows itself again a turn of the run loop later.
- **`URLs` is `ur_ls` in Ruby,** as in `document_picker(_, did_pick_documents_at_ur_ls:)`. A delegate's method with another name is never called, and nothing says so.
- **A room's view is made when somebody first enters it.** Until then its table is `nil`.
- **AppKit has no name for some of what VoiceOver finds:** the list in each column of an `NSBrowser`, and the stepper in an `NSDatePicker`. It makes them as somebody gets there, so `DatesRoom` names each list as it comes, and `DateField` the stepper as VoiceOver asks for it.
- **A view can draw before it has a size,** as a page of `NSPageController` does. An exception from a drawing ends the app, so `CakePortrait` draws nothing then.
- **A label set on a control isn't on its cell.** VoiceOver asks through both and finds it, and a walk through `accessibilityChildren` in the app doesn't. Ask from another program, as VoiceOver does.
- **A window's title bar covers its content.** Fill a view with `Build.fill`, which keeps to the safe area, and use `Build.cover` only for what may go under the toolbar.

## What it doesn't do

- **It opens one bakery at a time,** also for somebody who is in several. A second copy of the app finds the journal locked, says so, and quits.
