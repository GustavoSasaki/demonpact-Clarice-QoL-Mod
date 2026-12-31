require_relative 'test_helper'

class StackTest < Minitest::Test
  def test_party_can_hold_999_of_an_item
    assert_equal 999, Game_Party.new.max_item_number(:potion)
  end

  def test_shop_quantity_has_room_for_three_digits
    assert_equal 3, Window_ShopNumber.new.figures
  end
end
