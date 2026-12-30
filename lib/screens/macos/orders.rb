# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The orders that somebody looks for, by a part of the book, a text, or rules, for which
    # there is a bar under the toolbar.
    class Orders < Step::NSViewController
      attr_reader :table, :rule_bar

      def initialize(desk)
        @desk = desk
        super()
        @rule_bar = Step::NSTitlebarAccessoryViewController.new
        rule_bar.layout_attribute = Step::NSLayoutAttributeBottom
        # Room for a few rules, where AppKit would give it that of one row of buttons.
        rule_bar.automatically_adjusts_size = false
        rule_bar.view = Step::NSView.alloc.init_with_frame(Step::CGRect[0, 0, 600, 100])
        rule_bar.hidden = true
        rule_bar.view.hidden = true
      end

      def load_view
        @table = OrderTable.showing(@desk, COLUMNS.values) { @desk.found.lines }.make_sortable
        table.accessibility_label = Named[:orders, :orders]
        table.when_empty { @desk.found.nothing }
        @desk.memory.table(table, "orders")
        # The columns come back as somebody sorted them.
        table.sort_as_shown
        self.view = table.surface
        table.refresh
        @desk.watch_from(self) do |what|
          case what
          when :selection then table.choose_again
          when :orders, :search then table.refresh
          end
        end
      end

      # The rules to search by, once somebody asks for them.
      def rules = @rules ||= rule_editor.tap { |editor| Build.fill(rule_bar.view, Build.scroll(editor), margin: 4) }

      # Shows or hides the search by rules, which looks for every order again without it.
      def show_rules(shown)
        return if shown == rules_shown?

        @rules_shown = shown
        # Otherwise Tab would go through rules that nobody sees.
        rule_bar.view.hidden = !shown
        rule_bar.hidden = !shown
        search(nil)
      end

      def lists?(id) = @desk.found?(id)
      def rules_shown? = @rules_shown == true

      # The predicate editor's action.
      def search(_sender)
        @desk.find.look_by((rule(rules.predicate) if rules_shown?))
        @desk.tell(:search)
      end

      private

      TESTS = { Step::NSGreaterThanOrEqualToPredicateOperatorType => "at least", Step::NSLessThanOrEqualToPredicateOperatorType => "at most", Step::NSEqualToPredicateOperatorType => "is",
                Step::NSContainsPredicateOperatorType => "contains" }.freeze
      private_constant :TESTS

      # What a predicate asks, as the controller takes it. To hand each order to AppKit's own test of
      # it would take seconds with years of orders.
      def rule(predicate)
        return { fact: predicate.left_expression.key_path, test: TESTS.fetch(predicate.predicate_operator_type), value: predicate.right_expression.constant_value } if predicate.is_a?(Step::NSComparisonPredicate)

        parts = predicate.subpredicates.map { |part| rule(part) }
        predicate.compound_predicate_type == Step::NSOrPredicateType ? { any: parts } : { all: parts }
      end

      def rule_editor
        Step::NSPredicateEditor.new.tap do |editor|
          editor.row_templates = templates
          editor.can_remove_all_rows = false
          editor.object_value = Step::NSPredicate.predicate_with_format("tiers >= 3 AND paid == NO")
          editor.target = self
          editor.action = :search
          editor.autoresizing_mask = Step::NSViewWidthSizable
        end
      end

      # The rows that a rule can have: all or any of some, a text, a number, and a yes or no.
      def templates
        all_or_any = [Step::NSAndPredicateType, Step::NSOrPredicateType]
        contains = Step::NSContainsPredicateOperatorType
        numbers = [Step::NSGreaterThanOrEqualToPredicateOperatorType, Step::NSLessThanOrEqualToPredicateOperatorType, Step::NSEqualToPredicateOperatorType]
        [
          Step::NSPredicateEditorRowTemplate.alloc.init_with_compound_types(all_or_any),
          template(%w[customer message], [contains], right: Step::NSStringAttributeType, options: Step::NSCaseInsensitivePredicateOption),
          template(%w[tiers price], numbers, right: Step::NSInteger64AttributeType),
          template(["stage"], [Step::NSEqualToPredicateOperatorType], values: @desk.found.stages),
          template(%w[paid rush], [Step::NSEqualToPredicateOperatorType], values: [true, false])
        ]
      end

      def template(facts, operators, right: nil, values: nil, options: 0)
        left = facts.map { |fact| Step::NSExpression.expression_for_key_path(fact) }
        made = Step::NSPredicateEditorRowTemplate.alloc
        made = if values
          made.init_with_left_expressions(left, right_expressions: values.map { |value| Step::NSExpression.expression_for_constant_value(value) },
                                          modifier: Step::NSDirectPredicateModifier, operators:, options:)
        else
          made.init_with_left_expressions(left, right_expression_attribute_type: right, modifier: Step::NSDirectPredicateModifier, operators:, options:)
        end
        made.tap { name_choices(made) }
      end

      # The menus of a row have the facts as the search knows them, until they get names.
      def name_choices(template)
        names = { "0" => Named[:orders, :no], "1" => Named[:orders, :yes] }
        template.template_views.to_a.grep(Step::NSPopUpButton).flat_map { |menu| menu.item_array.to_a }.each { |item| item.title = names.fetch(item.title) { item.title.capitalize } }
      end
    end
  end
end
