require_relative 'event_helper'

class HintsTest < EventTestCase
  def common_event(id)
    Marshal.load(File.binread("#{EventTestCase::HINT_DATA}/CommonEvents.rvdata2"))[id].list
  end

  # The part of Yui's scene that announces the skill.
  def teleport_scene
    map = Marshal.load(File.binread("#{EventTestCase::HINT_DATA}/Map059.rvdata2"))
    list = map.events[10].pages[0].list
    from = list.index { |c| c.code == 401 && c.parameters[0].start_with?('Yui has learned "TELEPORT"') }
    list[from - 1, 3] + [RPG::EventCommand.new(0, 0, [])]
  end

  def position(words)
    $game_message.texts.index { |t| t.include?(words) }
  end

  def test_book_7_explains_the_enemy_box_before_sending_you_on
    run_event common_event(41)
    assert position('point your mouse at it')
    assert_operator position('point your mouse at it'), :<, position('Go to book 8.')
  end

  def test_book_5_explains_walking_dashing_and_the_log
    run_event common_event(39)
    ['click to walk', 'Caps Lock', 'middle click'].each do |words|
      assert position(words), words
      assert_operator position(words), :<, position('go to book 6.')
    end
  end

  def test_learning_teleport_explains_the_shortcut
    run_event teleport_scene
    assert_operator position('Yui has learned'), :<, position('together on the map')
  end

  def test_the_games_own_list_is_left_alone
    list = common_event(41)
    size = list.size
    2.times { run_event list }
    assert_equal size, list.size
  end

  def test_other_books_get_no_hint
    run_event common_event(9)
    refute position('point your mouse at it')
  end
end
