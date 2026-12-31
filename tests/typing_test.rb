require_relative 'event_helper'

class TypingTest < EventTestCase
  BACK, ENTER, SHIFT, LEFT_ARROW = 8, 13, 16, 37

  def setup
    super
    Fake.reset
    open_box
  end

  def open_box(actor_id = 10)
    actor = FakeActor.new(actor_id, '', [], 0)
    @edit = Window_NameEdit.new(actor, 6)
    @input = Window_NameInput.new(@edit)
  end

  # One frame with these keys held down.
  def frame(*keys)
    Fake.keys = Hash[keys.map { |k| [k.is_a?(String) ? k.ord : k, true] }]
    @input.update
  end

  def press(*keys)
    frame(*keys)
    frame
  end

  def test_types_small_letters_without_caps_lock
    press 'P'
    press 'E'
    assert_equal 'pe', @edit.name
  end

  def test_caps_lock_types_capitals_and_shift_reverses_it
    Fake.caps = true
    press 'A'
    press SHIFT, 'B'
    Fake.caps = false
    press SHIFT, 'C'
    assert_equal 'AbC', @edit.name
  end

  def test_types_digits_from_both_number_rows
    press '0'
    press 0x65 # numpad 5
    assert_equal '05', @edit.name
  end

  def test_holding_a_key_types_it_once
    frame 'A'
    frame 'A'
    assert_equal 'a', @edit.name
  end

  def test_a_key_already_held_when_the_box_opens_is_ignored
    Fake.keys = { 'Z'.ord => true }
    open_box
    frame 'Z'
    assert_equal '', @edit.name
  end

  def test_backspace_deletes
    press 'A'
    press BACK
    assert_equal '', @edit.name
  end

  def test_letters_and_shift_do_not_reach_the_game_buttons
    frame 'Z'
    frame # still ignored on the frame the key is let go
    frame SHIFT
    assert_equal 0, @input.handled
  end

  def test_enter_confirms_what_was_typed
    press 'A'
    press ENTER
    assert_equal 1, @input.confirmed
  end

  def test_enter_still_picks_from_the_grid_after_using_the_arrows
    press 'A'
    press LEFT_ARROW
    handled = @input.handled
    frame ENTER
    assert_equal 0, @input.confirmed
    assert_equal handled + 1, @input.handled
  end

  def test_nothing_is_typed_while_the_game_is_not_in_front
    Fake.window = 0
    press 'A'
    assert_equal '', @edit.name
  end

  def test_other_name_boxes_are_left_alone
    open_box 1
    press 'A'
    assert_equal '', @edit.name
    assert_equal 2, @input.handled
  end
end
