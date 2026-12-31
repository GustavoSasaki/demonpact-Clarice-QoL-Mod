require_relative 'event_helper'

class ChatLogTest < EventTestCase
  L = 76
  MIDDLE = 4

  def setup
    super
    Fake.reset
    Graphics.script = []
    ChatLog.key_pressed? # no key is held: forget the last test's
  end

  def teardown
    Graphics.script = []
    super
  end

  def say(*lines)
    lines.each { |line| $game_message.add(line) }
    Window_Message.new.process_all_text
    $game_message.texts.clear
  end

  def log
    $game_system.chat_log
  end

  def test_remembers_what_was_said
    say 'Hello.', 'How are you?'
    say 'Bye.'
    assert_equal ['Hello.', 'How are you?', '', 'Bye.'], log
  end

  def test_keeps_colours_and_drops_the_other_codes
    say '\C[2]Yui:\C[0]', 'Wait\.\| what\!\^ \{big\}'
    assert_equal ['\C[2]Yui:\C[0]', 'Wait what big'], log
  end

  def test_a_colour_carries_on_to_the_next_line
    say '\C[3]secret', 'code\C[0]'
    assert_equal ['\C[3]secret', '\C[3]code\C[0]'], log
  end

  def test_remembers_the_choice_taken
    $game_message.choices.concat(%w[Nah Sure])
    Window_ChoiceList.new(1).call_ok_handler
    assert_equal ['> Sure', ''], log.last(2) << ''
  end

  def test_only_keeps_the_latest_lines
    400.times { |i| say "line #{i}" }
    assert_equal 300, log.size
    assert_equal 'line 399', log.last
  end

  # Rows: 0-1 first message, 3 second, 5-7 third (2, 4 are the gaps).
  def open_log
    say 'a', 'b'
    say 'c'
    say 'd', 'e', 'f'
    Window_ChatLog.new
  end

  def test_opens_on_the_whole_latest_message
    assert_equal [5, 6, 7], open_log.highlighted
  end

  def test_up_and_down_go_message_by_message
    window = open_log
    window.cursor_up
    assert_equal [3], window.highlighted
    window.cursor_up
    assert_equal [0, 1], window.highlighted
    window.cursor_up
    assert_equal [0, 1], window.highlighted
    window.cursor_down
    window.cursor_down
    window.cursor_down
    assert_equal [5, 6, 7], window.highlighted
  end

  def test_pointing_at_any_line_picks_its_message
    window = open_log
    window.select(1)
    assert_equal [0, 1], window.highlighted
    window.cursor_down
    assert_equal [3], window.highlighted
  end

  def test_scrolls_to_show_the_whole_message
    window = open_log
    assert_equal 3, window.top_row # rows 3 to 7 on screen
    window.cursor_up
    window.cursor_up
    assert_equal 0, window.top_row
    window.cursor_down
    window.cursor_down
    assert_equal 3, window.top_row
  end

  def test_an_empty_line_does_not_split_a_message
    say 'a', '', 'b'
    assert_equal ['a', 'b'], log
  end

  # Runs one map frame with a key down, then plays the frames of the open log.
  def press_on(scene, key, *frames)
    Graphics.script = frames
    Fake.keys = { key => true }
    scene.update_basic
  end

  def test_l_opens_the_log_and_l_closes_it
    say 'Hello.'
    scene = Scene_Map.new
    press_on scene, L, {}, { L => true }
    assert_equal ['Hello.'], Window_ChatLog.last.drawn
    assert Window_ChatLog.last.sized_for_all_lines
    assert Window_ChatLog.last.disposed
    assert_empty Graphics.script
  end

  def test_middle_click_opens_it_too
    press_on Scene_Map.new, MIDDLE, {}, { L => true }
    assert_equal ['Nothing has been said yet.'], Window_ChatLog.last.drawn
  end

  def test_not_opened_in_battle
    Window_ChatLog.last = nil
    press_on Scene_Battle.new.tap { |s| s.extend(BattleBasics) }, L
    assert_nil Window_ChatLog.last
  end

  def test_esc_closes_it
    Window_ChatLog.last = nil
    Graphics.script = [{}, {}]
    Fake.keys = { L => true }
    Fake.triggers = [:B]
    Scene_Map.new.update_basic
    assert Window_ChatLog.last.disposed
  end

  def test_not_opened_from_other_screens
    Window_ChatLog.last = nil
    press_on Scene_Base.new, L
    assert_nil Window_ChatLog.last
  end
end
