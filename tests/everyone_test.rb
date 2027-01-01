require_relative 'event_helper'

# naKAMA, the mod's own code: every character joins at the start of a game.
class EveryoneTest < EventTestCase
  # Save-chan (24), Julia (20) and Clarice (27) force endings, so they stay out,
  # and so does Nell (17).
  EVERYONE = [*1..9, *11..16, 18, 19, 21, 22, 25, 26, 28, *32..37]
  WARNING = 'The naKAMA secret code is from the QoL mod'
  JOKE = "Don't go near guava trees,\nthey will hit you."

  AFTER = "(Just a joke, the code recruits\nmost of the characters.)"

  def type_it(*answers)
    SceneManager.typed << 'naKAMA'
    run_event $data_common_events[21].list, 'Write down', *answers, 'Nah'
  end

  def test_typing_it_warns_and_yes_brings_everyone
    type_it 'Yes'
    assert said?(WARNING)
    assert_includes $game_message.menus, %w[Yes No]
    assert_equal EVERYONE, $game_party.ids.sort
    assert_equal 1, $game_variables[14], 'cheat count'
    assert SecretCodes.active?('naKAMA')
    assert_includes SecretCodes.discovered, 'naKAMA'
    refute said?('Wrong code')
    assert said?(JOKE)
    texts = $game_message.texts
    assert texts.index { |t| t.include?(AFTER) } > texts.index { |t| t.include?(JOKE) }
  end

  def test_no_changes_nothing
    type_it 'No'
    assert_equal [1], $game_party.ids
    assert_equal 0, $game_variables[14]
    refute SecretCodes.active?('naKAMA')
    refute said?('Wrong code')
    refute said?(JOKE)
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
    refute said?(JOKE), 'only for a code written down'
  end

  def test_goiaba_is_no_joke_code
    SceneManager.typed << 'Goiaba'
    run_event $data_common_events[21].list, 'Write down', 'Nah'
    refute said?(JOKE)
    assert said?('Wrong code')
  end

  # Without Save-chan and Clarice there is nothing for walls to clash with.
  def test_walking_through_walls_does_not_block_it
    $game_switches[62] = true
    assert_nil SecretCodes.locked_reason('naKAMA')
    $game_switches[62] = false
    SecretCodes.discover('naKAMA')
    SecretCodes.toggle('naKAMA')
    assert_nil SecretCodes.locked_reason('gH0STT')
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
