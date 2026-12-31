require_relative 'event_helper'

class EndingsListTest < EventTestCase
  def finish(number, blood = false)
    $game_switches[67] = blood
    $game_message.add("Ending ##{number}:")
  end

  def commands
    Window_TitleCommand.new.symbols
  end

  def scene
    Scene_Endings.new.tap { |s| s.start }
  end

  def test_every_ending_in_the_game_is_recognised
    lists = GameData.common_events.compact.map(&:list)
    lists << GameData.map_event(43, 38) # only mentions "after Ending #10."
    # Ending #9 has no title: it is the meeting inside troop 79's battle.
    lists.concat(GameData.load('Troops')[79].pages.map(&:list))
    lists.flatten.select { |c| c.code == 401 }.each do |c|
      $game_message.add(c.parameters[0])
    end
    assert_equal Endings::NAMES.keys, Endings.finished
    assert_equal (1..10).to_a, Endings.finished
  end

  def test_a_mention_of_an_ending_does_not_count
    $game_message.add('after Ending #10.')
    assert_equal [], Endings.finished
  end

  def test_finishing_an_ending_unlocks_skipping
    finish 4
    assert SecretStore[:ending_done]
    refute SecretStore[:blood_done]
  end

  def test_meeting_clarice_is_ending_9
    $game_message.add('I wonder what image you put here, friend.')
    assert_equal ['#9  One step left'], scene.list.drawn
  end

  def test_title_has_no_endings_option_before_the_first_one
    assert_equal [:new_game, :continue, :shutdown], commands
  end

  def test_title_offers_endings_before_shutdown_afterwards
    finish 2
    new_game
    SecretStore.reload
    assert_equal [:new_game, :continue, :endings, :shutdown], commands
  end

  def test_lists_only_the_finished_endings
    finish 5
    finish 2
    assert_equal ['#2  Julia', '#5  Corrupted'], scene.list.drawn
  end

  def test_shows_question_marks_for_the_rest_after_a_blood_mode_ending
    finish 2, true
    drawn = scene.list.drawn
    assert_equal 10, drawn.size
    assert_equal ['#1  ??????', '#2  Julia'], drawn.first(2)
    assert_equal '#10  ??????', drawn.last
  end
end
