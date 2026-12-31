require_relative 'walk_helper'

class WalkTest < WalkTestCase
  def test_walks_to_the_clicked_tile
    build 'P....', '.....'
    click 3, 1
    assert_equal [3, 1], position
    assert_equal 0, player.actions
  end

  def test_takes_one_step_each_frame
    build 'P....'
    frame [3, 0]
    assert_equal [1, 0], position
  end

  def test_walks_around_walls
    build 'P#...', '.#.#.', '...#.'
    click 4, 2
    assert_equal [4, 2], position
  end

  def test_an_unreachable_tile_does_nothing
    build 'P#..'
    click 3, 0
    assert_equal [0, 0], position
  end

  def test_walks_up_to_a_person_and_talks
    build 'P...N'
    click 4, 0
    assert_equal [3, 0], position
    assert_equal 6, player.direction
    assert_equal 1, player.actions
  end

  def test_talks_across_a_counter
    build 'P..-N'
    click 4, 0
    assert_equal [2, 0], position
    assert_equal 1, player.actions
  end

  def test_turns_to_a_wall_without_acting
    build 'P..#'
    click 3, 0
    assert_equal [2, 0], position
    assert_equal 0, player.actions
  end

  def test_goes_around_doorways_on_the_way
    build 'PD..', '....'
    frame [3, 0]
    10.times { frame }
    assert_equal [3, 0], position
    refute_includes player.visited, [1, 0]
  end

  def test_walks_into_a_clicked_doorway
    build 'P.D'
    click 2, 0
    assert_equal [2, 0], position
  end

  def test_the_keyboard_stops_the_walk
    build 'P....'
    frame [4, 0]
    Fake.held = [:B]
    Input.define_singleton_method(:dir4) { 4 }
    frame
    Input.define_singleton_method(:dir4) { 0 }
    assert_equal [0, 0], position # the key's own step
    5.times { frame }
    assert_equal [0, 0], position
  end

  def test_right_click_stops_the_walk
    build 'P....'
    frame [4, 0]
    frame [0, 0], 2
    5.times { frame }
    assert_equal [1, 0], position
  end

  def test_an_event_stops_the_walk
    build 'P....'
    frame [4, 0]
    $game_map.running = true
    frame
    $game_map.running = false
    5.times { frame }
    assert_equal [1, 0], position
  end

  def test_clicking_does_not_use_what_is_in_front
    build 'PN...', '.....'
    frame [3, 1]
    refute player.check_action_event
    assert_equal 0, player.actions
  end

  def test_the_keyboard_can_still_use_things
    build 'PN'
    assert player.check_action_event
  end
end
