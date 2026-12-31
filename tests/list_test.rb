require_relative 'event_helper'

class ListTest < EventTestCase
  def setup
    super
    SecretCodes.discover('sOCKs')
    SecretCodes.discover('BLOOD')
    @scene = Scene_SecretCodes.new
    @scene.start
    @list = @scene.list
  end

  def choose(row)
    @list.select(row)
    @scene.on_ok
  end

  def test_shows_a_box_the_code_and_what_it_does
    assert_equal ['[ ]', 'BLOOD', 'Original, harder story'],
                 @list.drawn.first(3)
    assert_includes @list.drawn, 'Apply'
    assert_equal 3, @list.item_max
  end

  def test_choosing_a_row_ticks_and_unticks_it
    choose 0
    assert_includes @list.drawn, '[x]'
    choose 0
    refute_includes @list.drawn, '[x]'
  end

  def test_locked_rows_are_marked_and_cannot_be_chosen
    $game_switches[1] = true
    @list.refresh
    assert_includes @list.drawn, 'new game only'
    @list.select(0)
    refute @list.current_item_enabled?
    @list.select(1)
    assert @list.current_item_enabled?
  end

  def test_help_explains_why_a_row_is_locked
    $game_switches[1] = true
    @list.select(0)
    @list.update_help
    assert_equal "Original, harder story\nLocked: new game only", @scene.help.text
  end

  def test_apply_hands_back_the_ticked_codes_and_leaves
    choose 1
    choose 2
    assert_equal ['sOCKs'], SecretCodes.take_pending
    assert @scene.left
  end
end
