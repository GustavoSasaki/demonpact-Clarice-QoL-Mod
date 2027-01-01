require_relative 'event_helper'

class MenuTest < EventTestCase
  def open_menu(*answers)
    run_event $data_common_events[21].list, *answers
  end

  def test_sure_is_hidden_until_a_code_is_discovered
    open_menu 'Nah'
    assert_equal [['Nah', 'Write down']], $game_message.menus
    assert said?('Nevermind.')
  end

  def test_sure_appears_once_a_code_is_discovered
    SecretCodes.discover('PENgin')
    open_menu 'Nah'
    assert_equal [['Nah', 'Sure', 'Write down']], $game_message.menus
  end

  SKIP_HINT = 'You can skip text'

  def test_a_new_game_says_in_green_how_to_skip
    open_menu 'Nah'
    assert said?(SKIP_HINT)
    assert said?('\\C[3]')
  end

  def test_the_skip_hint_stops_after_five_times
    shown = (1..7).map do
      new_game
      SecretStore.reload
      open_menu 'Nah'
      said?(SKIP_HINT)
    end
    assert_equal [true] * 5 + [false] * 2, shown
  end

  def test_nothing_about_skipping_once_the_game_is_under_way
    SecretStore[:ending_done] = true
    $game_switches[1] = true
    open_menu 'Nah'
    refute said?(SKIP_HINT)
  end

  def test_write_down_works_as_before_and_returns_to_the_menu
    SceneManager.typed << 'PENgin'
    open_menu 'Write down', 'Nah'
    assert_equal 1, $game_party.items['item49']
    assert_equal ['Nah', 'Sure', 'Write down'], $game_message.menus.last
    refute said?('another code')
  end

  def test_a_wrong_code_returns_to_the_menu
    SceneManager.typed << 'zzzzzz'
    open_menu 'Write down', 'Nah'
    assert said?('Wrong code.')
    assert_equal 2, $game_message.menus.size
  end

  def test_sure_applies_the_codes_picked_in_the_list
    SecretCodes.discover('sOCKs')
    SceneManager.picks << %w[sOCKs]
    open_menu 'Sure', 'Nah'
    assert_equal [Scene_SecretCodes], SceneManager.opened
    assert_equal 10, $game_party.items['item3']
    assert SecretCodes.active?('sOCKs')
  end

  def test_the_menu_closes_when_a_code_leaves_the_map
    SceneManager.typed << 'credit'
    open_menu 'Write down', 'Yes'
    assert_equal 1, $game_player.transfers.size
    assert_equal 2, $game_message.menus.size
  end
end
