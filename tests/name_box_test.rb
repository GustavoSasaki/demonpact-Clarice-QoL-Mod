require_relative 'event_helper'

# What is already written in the name box when it opens.
class NameBoxTest < EventTestCase
  def open_menu(*answers)
    run_event $data_common_events[21].list, *answers
  end

  def type(*words)
    SceneManager.typed.concat(words)
  end

  def test_empty_after_a_code_that_works
    type 'PENgin', 'sOCKs'
    open_menu 'Write down', 'Write down', 'Nah'
    assert_equal ['', ''], SceneManager.prefills
  end

  def test_keeps_the_text_of_a_wrong_code_so_it_can_be_fixed
    type 'PENgim', 'PENgin'
    open_menu 'Write down', 'Write down', 'Nah'
    assert_equal ['', 'PENgim'], SceneManager.prefills
  end

  def test_empty_after_a_code_that_is_refused_as_active
    $game_system.active_codes['naKAMA'] = true
    type 'naKAMA', 'zzzzzz'
    open_menu 'Write down', 'Write down', 'Nah'
    assert_equal ['', ''], SceneManager.prefills
  end

  def test_empty_when_you_talk_to_the_bot_again
    type 'PENgim', 'PENgin'
    open_menu 'Write down', 'Nah'
    open_menu 'Write down', 'Nah'
    assert_equal ['', ''], SceneManager.prefills
  end

  def test_empty_after_applying_from_the_list
    SecretCodes.discover('sOCKs')
    SceneManager.picks << %w[sOCKs]
    type 'zzzzzz'
    open_menu 'Sure', 'Write down', 'Nah'
    assert_equal [''], SceneManager.prefills
  end

  def test_empty_for_each_word_of_the_engage_puzzle
    type 'ENGAGE', 'RIDLEY', 'MOTHER', 'FUCKER'
    open_menu 'Write down', 'Yes', 'Nah'
    assert_equal ['', '', '', ''], SceneManager.prefills
    assert_includes SecretCodes.discovered, 'ENGAGE'
  end
end
