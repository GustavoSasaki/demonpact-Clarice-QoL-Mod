require_relative 'event_helper'

class EndingTest < EventTestCase
  # The transfers to the credits, taken from the real events.
  def credits_jumps(list)
    list.select { |c| c.code == 201 && c.parameters[1] == 91 }
  end

  def reach(jumps)
    refute_empty jumps
    run_event [jumps.first, RPG::EventCommand.new]
  end

  def good_ending
    credits_jumps(GameData.map_event(89, 1, 4))
  end

  def test_both_endings_count
    [good_ending, credits_jumps($data_common_events[95].list)].each do |jumps|
      SecretStore[:ending_done] = false
      reach jumps
      assert SecretStore[:ending_done]
    end
  end

  def test_the_credit_code_is_not_an_ending
    reach credits_jumps($data_common_events[21].list)
    refute SecretStore[:ending_done]
  end

  def test_question_marks_need_an_ending_in_blood_mode
    SecretCodes.discover('BLOOD')
    reach good_ending
    assert_equal ['BLOOD'], SecretCodes.rows
    $game_switches[67] = true
    reach good_ending
    new_game
    SecretStore.reload
    assert_equal 24, SecretCodes.rows.size
    assert_equal ['BLOOD'] + [nil] * 23, SecretCodes.rows
  end

  def test_question_mark_rows_have_no_box_and_cannot_be_chosen
    SecretCodes.discover('BLOOD')
    SecretStore[:blood_done] = true
    scene = Scene_SecretCodes.new
    scene.start
    assert_equal 25, scene.list.item_max
    assert_includes scene.list.drawn, '??????'
    assert_equal 1, scene.list.drawn.count('[ ]')
    scene.list.select(1)
    refute scene.list.current_item_enabled?
    scene.on_ok
    refute scene.left, 'must not be mistaken for Apply'
  end
end
