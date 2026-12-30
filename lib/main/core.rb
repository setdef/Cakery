# frozen_string_literal: true

# All of the app but its screens, which every one of them shares. bakery/ has what there is at the
# bakery, and in a folder for each part of the work, what somebody does there. adapters/ has what stands
# between that and a screen, storage/ how it is kept, and sample.rb here a day to try it on. None of it
# knows of Step.
require_relative "../storage/bakeries"
require_relative "../storage/search_record"
require_relative "../adapters/typing/numbers"
require_relative "sample"
require_relative "trial"
require_relative "../adapters/words"
{
  staff: %w[name_people share_bakery work_together remind_staff],
  common: %w[name_list],
  orders: %w[take_order edit_order look_up_order find_orders browse_dates draft_order],
  baking: %w[plan_day run_oven work_today],
  recipes: %w[see_recipes write_recipe stop_baking],
  showpieces: %w[draft_showpiece stop_showing],
  pantry: %w[stock_pantry fill_in_shelf],
  opening: %w[set_up_shop],
  customers: %w[know_customers forget_customer]
}.each { |part, names| names.each { |name| require_relative "../bakery/#{part}/#{name}" } }
require_relative "presenters"
require_relative "around"
require_relative "house"
require_relative "opening"
