require_relative 'event_helper'

class ApplyTest < EventTestCase
  def apply(code)
    command = RPG::EventCommand.new(355, 0, ["SecretCodes.apply('#{code}', self)"])
    run_event [command, RPG::EventCommand.new]
  end

  # naKAMA asks first; everyone_test.rb covers it.
  (SecretCodes::CODES - ['naKAMA']).each do |code|
    define_method("test_#{code}_applies_without_asking") do
      apply code
      assert_equal [], $game_message.menus
      assert_equal 1, $game_variables[14], 'cheat count'
      assert SecretCodes.active?(code)
    end
  end

  def test_applying_has_the_same_effect_as_typing
    apply 'BLOOD'
    assert $game_switches[67]
    apply 'fl0ppy'
    assert_includes $game_party.ids, 24
    apply 'sOCKs'
    assert_equal 10, $game_party.items['item3']
  end

  def test_eezzz_gives_everyone_50_hp
    apply 'eeZZZ'
    assert_equal 150, $game_actors[1].mhp
    assert_equal 1, $game_variables[63]
  end

  def test_engage_gives_its_reward_without_the_puzzle
    apply 'ENGAGE'
    assert_includes $game_party.ids, 27
    assert_equal [], SceneManager.opened
  end

  def test_typing_a_code_that_works_makes_it_active
    SceneManager.typed << 'PENgin'
    run_event $data_common_events[21].list, 'Write down', 'Nah'
    assert SecretCodes.active?('PENgin')
  end

  def test_a_refused_code_is_discovered_but_not_active
    $game_switches[1] = true
    SceneManager.typed << 'gH0STT'
    run_event $data_common_events[21].list, 'Write down', 'Nah'
    assert_includes SecretCodes.discovered, 'gH0STT'
    refute SecretCodes.active?('gH0STT')
  end

  def test_active_codes_start_over_with_a_new_game
    apply 'PENgin'
    new_game
    refute SecretCodes.active?('PENgin')
  end
end
