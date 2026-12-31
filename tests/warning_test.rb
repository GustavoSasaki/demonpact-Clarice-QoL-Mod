require_relative 'event_helper'

# The real new game event (map 9, event 1).
class WarningTest < EventTestCase
  def intro
    GameData.map_event(9, 1)
  end

  def test_warns_on_the_first_new_game
    run_event intro, 'Okay sure', 'Nah'
    assert said?('This is a mature themed game.')
  end

  def test_skips_the_whole_warning_after_reaching_the_code_menu
    run_event intro, 'Okay sure', 'Nah'
    new_game
    run_event intro, 'Nah'
    refute said?('mature themed')
    refute said?('work of fiction')
    assert said?('secret code')
  end

  def test_reading_more_info_counts_too
    run_event intro, 'More info', 'Okay sure', 'Nah'
    new_game
    run_event intro, 'Nah'
    refute said?('mature themed')
  end
end
