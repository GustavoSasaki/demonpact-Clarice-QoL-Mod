require_relative 'event_helper'

# naKAMA, the mod's own code: every character joins at the start of a game.
class EveryoneTest < EventTestCase
  EVERYONE = [*1..9, *11..22, *24..28, *32..37]
  WARNING = 'This is a secret mode from the mod'

  def type_it(*answers)
    SceneManager.typed << 'naKAMA'
    run_event $data_common_events[21].list, 'Write down', *answers, 'Nah'
  end

  def test_typing_it_warns_and_yes_brings_everyone
    type_it 'Yes'
    assert said?(WARNING)
    assert_includes $game_message.menus, %w[Yes No]
    assert_equal EVERYONE, $game_party.ids.sort
    assert_equal 'Julia', $game_actors[20].name
    assert_equal 1, $game_variables[14], 'cheat count'
    assert SecretCodes.active?('naKAMA')
    assert_includes SecretCodes.discovered, 'naKAMA'
    refute said?('Wrong code')
  end

  def test_no_changes_nothing
    type_it 'No'
    assert_equal [1], $game_party.ids
    assert_equal 0, $game_variables[14]
    refute SecretCodes.active?('naKAMA')
    refute said?('Wrong code')
  end

  def test_it_only_works_on_a_new_game
    $game_switches[1] = true
    type_it
    assert_equal [1], $game_party.ids
    refute said?(WARNING)
    assert said?('new game only')
    assert_equal 'new game only', SecretCodes.locked_reason('naKAMA')
  end

  def test_applying_from_the_list_asks_too
    SecretCodes.discover('naKAMA')
    SecretCodes.toggle('naKAMA')
    SceneManager.picks << %w[naKAMA]
    run_event $data_common_events[21].list, 'Sure', 'Yes', 'Nah'
    assert said?(WARNING)
    assert_equal EVERYONE, $game_party.ids.sort
  end

  def test_walking_through_walls_clashes_with_it
    $game_switches[62] = true
    assert_equal 'you can walk through walls', SecretCodes.locked_reason('naKAMA')
    $game_switches[62] = false
    SecretCodes.discover('naKAMA')
    SecretCodes.toggle('naKAMA')
    assert_equal 'clashes with naKAMA', SecretCodes.locked_reason('gH0STT')
    assert_nil SecretCodes.locked_reason('fl0ppy')
  end

  def test_the_other_sophie_does_not_join_a_second_time
    type_it 'Yes'
    $game_actors[28].name = 'Sophie'
    $data_actors = { 39 => Struct.new(:name).new('Sophie') }
    run_event [RPG::EventCommand.new(129, 0, [39, 0, false]), RPG::EventCommand.new]
    refute_includes $game_party.ids, 39
  end

  def test_a_character_who_left_can_come_back
    type_it 'Yes'
    $game_party.remove_actor(25)
    $game_actors[4].name = 'George'
    $data_actors = { 25 => Struct.new(:name).new('George') }
    run_event [RPG::EventCommand.new(129, 0, [25, 0, false]), RPG::EventCommand.new]
    assert_includes $game_party.ids, 25
  end
end
