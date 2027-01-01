require_relative 'event_helper'

class SkipTest < EventTestCase
  def setup
    super
    Fake.reset
    Fake.window = 0
    Input.update
    @window = Window_Message.new
  end

  # Frames spent waiting at the end of a page, or nil if it never moves on.
  def frames_to_advance
    fiber = Fiber.new { @window.input_pause; :done }
    60.times { |frame| return frame if fiber.resume == :done }
    nil
  end

  def test_holding_esc_moves_to_the_next_page_at_once
    Fake.held = [:B]
    assert_equal 1, frames_to_advance
  end

  def test_holding_esc_writes_the_text_at_once
    Fake.held = [:B]
    @window.update_show_fast
    assert @window.show_fast
  end

  def test_pressing_partway_through_the_wait_starts_skipping
    fiber = Fiber.new { @window.input_pause; :done }
    3.times { fiber.resume }
    Fake.held = [:B]
    assert_equal :done, fiber.resume
  end

  def hold_the_c_key
    Fake.window = 1
    Fake.keys = { 0x43 => true }
  end

  def test_holding_c_skips_like_esc
    hold_the_c_key
    assert_equal 1, frames_to_advance
    @window.update_show_fast
    assert @window.show_fast
  end

  def test_c_stops_at_a_message_never_seen_before
    hold_the_c_key
    show 'Something new'
    assert_nil frames_to_advance
  end

  def test_c_pressed_in_another_program_does_nothing
    hold_the_c_key
    Fake.window = 0
    assert_nil frames_to_advance
  end

  def test_without_esc_the_page_waits_for_a_press
    assert_nil frames_to_advance
    Fake.triggers = [:C]
    assert_equal 10, frames_to_advance
  end

  def test_no_ending_is_needed
    SecretStore[:ending_done] = false
    Fake.held = [:B]
    assert_equal 1, frames_to_advance
  end

  def test_seen_messages_are_skipped_in_battle_too
    $game_party = Struct.new(:in_battle).new(true)
    Fake.held = [:B]
    assert_equal 1, frames_to_advance
  end

  def test_holding_the_right_mouse_button_does_not_skip
    Fake.window = 1
    Fake.keys = { 2 => true }
    Input.update
    Input.update
    assert_nil frames_to_advance
  end

  def show(text)
    $game_message = Game_Message.new
    $game_message.add(text)
    @window.process_all_text
  end

  def test_skipping_stops_at_a_message_never_seen_before
    Fake.held = [:B]
    show 'Something new'
    @window.update_show_fast
    refute @window.show_fast
    assert_nil frames_to_advance
  end

  def test_a_message_seen_before_is_skipped
    show 'Old news'
    show 'Old news'
    Fake.held = [:B]
    assert_equal 1, frames_to_advance
  end

  def test_seen_messages_are_remembered_after_the_game_is_closed
    show 'Old news'
    SeenMessages.reload
    show 'Old news'
    Fake.held = [:B]
    assert_equal 1, frames_to_advance
  end

  def test_a_new_message_can_still_be_passed_by_pressing
    show 'Something new'
    Fake.triggers = [:C]
    assert_equal 10, frames_to_advance
  end

  def test_each_message_is_written_down_once
    3.times { show 'Old news' }
    assert_equal 4, File.size(SeenMessages.path)
  end
end
