require_relative 'event_helper'

# naCAMA, the mod's own code: most characters join at the start of a game.
class EveryoneTest < EventTestCase
  EVERYONE = [*1..9, *11..16, 18, 19, 21, 22, 25, 26, 28, 32, *34..37]
  WARNING = 'The naCAMA secret code is from the QoL mod'
  JOKE = "Don't go near guava trees,\nthey will hit you.\n" \
         "(just a joke, this makes most\ncharacters join)"

  def type_it(*answers)
    SceneManager.typed << 'naCAMA'
    run_event $data_common_events[21].list, 'Write down', *answers, 'Nah'
  end

  def test_typing_it_warns_and_yes_brings_everyone
    type_it 'Yes'
    assert said?(WARNING)
    assert_includes $game_message.menus, %w[Yes No]
    assert_equal EVERYONE, $game_party.ids.sort
    assert_equal 1, $game_variables[14], 'cheat count'
    assert SecretCodes.active?('naCAMA')
    assert_includes SecretCodes.discovered, 'naCAMA'
    refute said?('Wrong code')
    assert said?(JOKE)
  end

  def test_it_leaves_out_nell_julia_save_chan_clarice_and_ivan
    type_it 'Yes'
    [17, 20, 24, 27, 33].each {|id| refute_includes $game_party.ids, id }
    refute_equal 'Julia', $game_actors[20].name
  end

  def test_sophie_joins_happy_with_her_side_quest_done
    type_it 'Yes'
    sophie = $game_actors[28]
    assert_equal 33, sophie.class_id, 'Sweet girl'
    assert_equal 55, sophie.level, 'three stages of 18 levels'
    assert_equal({ 1 => 66 }, sophie.equips)
    assert_equal ['CustomActor2', 3, 'CustomActor4', 6], sophie.graphic
    assert_equal 42, $game_variables[73], 'foxes recovered'
    assert_equal 2, $game_variables[72], 'quest over'
  end

  # The speed Yui's spell gives, which can't be bought once she has joined.
  def walk_speed
    $game_player.instance_variable_get(:@move_speed)
  end

  def test_you_walk_faster_as_yui_is_already_in_the_team
    type_it 'Yes'
    assert_equal 5, walk_speed
  end

  def test_no_changes_nothing
    type_it 'No'
    assert_nil walk_speed
    assert_equal [1], $game_party.ids
    assert_equal 0, $game_variables[14]
    refute said?(JOKE)
    refute SecretCodes.active?('naCAMA')
    refute said?('Wrong code')
  end

  def test_it_only_works_on_a_new_game
    $game_switches[1] = true
    type_it
    assert_equal [1], $game_party.ids
    refute said?(WARNING)
    assert said?('new game only')
    assert_equal 'new game only', SecretCodes.locked_reason('naCAMA')
  end

  def test_applying_from_the_list_asks_too
    SecretCodes.discover('naCAMA')
    SecretCodes.toggle('naCAMA')
    SceneManager.picks << %w[naCAMA]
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

  def test_walking_through_walls_clashes_with_it
    $game_switches[62] = true
    assert_equal 'you can walk through walls', SecretCodes.locked_reason('naCAMA')
    $game_switches[62] = false
    SecretCodes.discover('naCAMA')
    SecretCodes.toggle('naCAMA')
    assert_equal 'clashes with naCAMA', SecretCodes.locked_reason('gH0STT')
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
