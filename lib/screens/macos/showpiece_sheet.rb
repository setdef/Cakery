# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # One of the cakes that the bakery shows as ideas, to add or to change.
    class ShowpieceSheet
      # The fields of a cake show the `form` and change it by the `filling`, as they do that of an order.
      attr_reader :sheet, :name, :fields, :filling

      # `filling` is what House#showpiece gives. The block gets the id of the cake once somebody is done.
      def initialize(filling, &done)
        @filling = filling
        shown = form
        @name = TextField.with(shown.name, example: Named[:cakes, :garden_party], width: 180, says: Named[:cakes, :name]) { show }
        @portrait = Build.height(Build.width(CakePortrait.new, 230), 260)
        @fields = CakeFields.new(self) { show }
        parts = Build.column(Build.form({ Named[:cakes, :name] => name }), fields.view, spacing: 12)
        @sheet = Sheet.new(shown.title, Build.row(@portrait, parts, spacing: 20), done: shown.done) { write_down(&done) }
        show
      end

      def form = Looked.at(filling)
      def open_on(window) = sheet.open_on(window, name)

      private

      def show
        filling.first.name(name.text)
        shown = form
        @portrait.cake = shown.look
        fields.show(shown)
        sheet&.ready(shown.complete, why: shown.trouble)
      end

      def write_down
        controller, shown = filling
        controller.write_down
        yield shown.written
      end
    end
  end
end
