require_relative 'walk_helper'
require 'tmpdir'

class DashTest < WalkTestCase
  def setup
    super
    build 'P'
  end

  def test_caps_lock_dashes_without_holding_anything
    refute player.dash?
    Fake.caps = true
    assert player.dash?
  end

  # On Linux the game may not hear about a Caps Lock set before it started,
  # but the keyboard's light does.
  def with_lights(*values)
    Dir.mktmpdir do |dir|
      values.each_with_index {|v, i| File.write("#{dir}/#{i}", "#{v}\n") }
      SecretKeyboard.lights = "#{dir}/*"
      yield dir
    end
  ensure
    SecretKeyboard.lights = SecretKeyboard::LIGHTS
  end

  def test_caps_lock_set_before_the_game_is_read_from_the_keyboard_light
    with_lights(0, 1) { assert player.dash? }
  end

  def test_the_light_wins_when_the_game_is_out_of_date
    Fake.caps = true
    with_lights(0) { refute player.dash? }
  end

  def test_turning_the_light_off_stops_the_dash
    with_lights(1) do |dir|
      assert player.dash?
      File.write("#{dir}/0", "0\n")
      refute player.dash?
    end
  end

  def test_shift_still_dashes
    Fake.held = [:A]
    assert player.dash?
  end

  def test_no_dashing_where_the_map_forbids_it
    Fake.caps = true
    $game_map.disable_dash = true
    refute player.dash?
  end

  def test_no_dashing_in_a_vehicle
    Fake.caps = true
    player.vehicle = :boat
    refute player.dash?
  end
end
