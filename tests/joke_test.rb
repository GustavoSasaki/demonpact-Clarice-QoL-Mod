require_relative 'event_helper'

class JokeTest < EventTestCase
  def test_goiaba_warns_about_guava_trees_and_does_nothing_else
    SceneManager.typed << 'Goiaba'
    run_event $data_common_events[21].list, 'Write down', 'Nah'
    assert said?("Don't go near guava trees,\nthey will hit you.")
    refute said?('Wrong code')
    assert_equal [1], $game_party.ids
    assert_equal 0, $game_variables[14]
    assert_equal [], SecretCodes.discovered
  end
end
