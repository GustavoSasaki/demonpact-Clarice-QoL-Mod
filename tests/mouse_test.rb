require_relative 'test_helper'

class MousePositionTest < MouseTestCase
  def test_scales_client_position_to_game_resolution
    Fake.client = [1088, 832]
    frame 200, 100
    assert_equal [100, 50], [Mouse.x, Mouse.y]
  end

  def test_no_position_outside_the_game_window
    frame 544, 10
    assert_nil Mouse.x
  end

  def test_no_position_when_game_is_not_active
    Fake.window = 0
    frame 10, 10
    assert_nil Mouse.x
  end

  def test_moved_only_when_position_changes
    frame 10, 10
    assert Mouse.moved?
    frame 10, 10
    refute Mouse.moved?
  end
end

class MouseInputTest < MouseTestCase
  def test_left_click_confirms_and_right_click_cancels
    frame 10, 10, LEFT
    assert Input.trigger?(:C)
    refute Input.trigger?(:B)
    frame 10, 10, RIGHT
    assert Input.trigger?(:B)
  end

  def test_holding_a_button_clicks_once
    frame 10, 10, LEFT
    frame 10, 10, LEFT
    refute Input.trigger?(:C)
  end

  def test_click_outside_the_window_is_ignored
    frame(-1, 10, LEFT)
    refute Input.trigger?(:C)
  end

  def test_keyboard_still_works
    Fake.triggers = [:C]
    assert Input.trigger?(:C)
  end
end

class MouseMenuTest < MouseTestCase
  def setup
    super
    @window = Window_Selectable.new
  end

  def test_hovering_selects_the_item_and_plays_a_sound
    frame 20, 12 + 24 + 5
    @window.process_cursor_move
    assert_equal 1, @window.index
    assert_equal 1, Fake.sounds
  end

  def test_resting_pointer_does_not_override_the_keyboard
    frame 20, 40
    frame 20, 40
    @window.process_cursor_move
    assert_equal 0, @window.index
  end

  def test_scrolled_list_picks_the_visible_row
    @window.oy = 24
    frame 20, 17
    assert_equal 1, @window.mouse_item
  end

  def test_window_inside_a_viewport
    @window.viewport = Viewport.new(Rect.new(100, 0, 444, 416), 0, 0)
    frame 120, 17
    assert_equal 0, @window.mouse_item
  end

  def test_left_click_on_item_selects_and_handles_it
    frame 20, 65, LEFT
    @window.process_handling
    assert_equal 2, @window.index
    assert_equal 1, @window.handled
  end

  def test_left_click_outside_items_does_nothing
    frame 300, 200, LEFT
    @window.process_handling
    assert_equal 0, @window.handled
  end
end

class MouseBattleTest < MouseTestCase
  Enemy = Struct.new(:bitmap, :visible, :opacity, :battler,
                     :x, :y, :z, :ox, :oy, :viewport)

  def setup
    super
    @scene = Scene_Battle.new
    @scene.spriteset = Spriteset_Battle.new
    @scene.spriteset.enemy_sprites = []
  end

  WET = State.new(3, 'Wet', 99, 0)
  OIL = State.new(4, 'Oil', 103, 0)

  # A 100x100 enemy whose top-left corner is at (100, 100).
  def add_enemy(states: [WET], z: 0, alive: true, alpha: 255)
    battler = Game_Battler.new('Slime', alive)
    battler.states = states
    @scene.spriteset.enemy_sprites <<
      Enemy.new(Bitmap.new(100, 100, alpha), true, 255, battler,
                150, 200, z, 50, 100,
                Viewport.new(Rect.new(0, 0, 544, 416), 0, 0))
    battler
  end

  def hover(x = 150, y = 150)
    frame x, y
    @scene.update_basic
    @scene.mouse_name
  end

  def test_shows_the_status_icon_and_no_text
    add_enemy
    label = hover
    assert label.visible
    assert_equal [99], label.bitmap.icons
    assert_equal [], label.bitmap.texts
    assert_equal [134, 114], [label.x, label.y]
  end

  MONSTER = 9.99
  PERSON = 0.3

  def add_kind(rate)
    add_enemy(states: []).tap { |enemy| enemy.golden_stick = rate }
  end

  # The HP shown when hovering over that kind of enemy, if any.
  def seen(rate, *ids)
    party(*ids)
    @scene.spriteset.enemy_sprites.clear
    add_kind(rate)
    label = hover
    label.visible ? label.bitmap.texts : []
  end

  def test_abby_and_bob_see_the_life_of_monsters_only
    [32, 26].each { |id| assert_equal ['80'], seen(MONSTER, 1, id) }
    [32, 26].each { |id| assert_equal [], seen(PERSON, 1, id) }
  end

  def test_suzan_and_young_george_see_the_life_of_people
    [13, 25].each { |id| assert_equal ['80'], seen(PERSON, 1, id) }
  end

  def test_they_do_not_see_the_life_of_monsters
    assert_equal [], seen(MONSTER, 13, 25)
  end

  def test_george_sees_people_only_after_suzan_has_died
    add_kind PERSON
    party 4
    refute hover.visible
    $game_party.members.first.skills << 10 # Low blow, learned at her death
    assert_equal ['80'], hover.bitmap.texts
  end

  def test_the_look_of_an_enemy_can_make_it_a_monster
    party 32
    enemy = add_kind PERSON
    enemy.battler_name = 'erick1'
    refute hover.visible
    enemy.battler_name = 'erick monster1' # transforms during the fight
    assert_equal ['80'], hover.bitmap.texts
  end

  def test_nobody_sees_the_life_of_the_cheat_bot
    party 32, 26, 13, 25
    enemy = add_kind MONSTER
    enemy.battler_name = 'CheatGOD420'
    refute hover.visible
    enemy.golden_stick = PERSON
    refute hover.visible
  end

  def test_life_sits_above_the_status_icons
    party 32
    add_enemy.golden_stick = MONSTER
    bitmap = hover.bitmap
    assert_equal ['80'], bitmap.texts
    assert_equal [[52, 28]], bitmap.spots # (128 - 24) / 2
    assert_equal [128, 56], [bitmap.width, bitmap.height]
  end

  def test_life_updates_while_hovering
    party 32
    enemy = add_kind MONSTER
    hover
    enemy.hp = 15
    assert_equal ['15'], hover.bitmap.texts
  end

  def test_hidden_for_an_enemy_without_status
    add_enemy states: []
    refute hover.visible
  end

  def test_hidden_while_a_skill_or_item_list_is_open
    add_enemy
    [:skill_window=, :item_window=].each do |setter|
      list = Window_Selectable.new
      @scene.public_send(setter, list)
      refute hover.visible
      list.visible = false
      assert hover.visible
    end
  end

  def test_frontmost_enemy_wins
    add_enemy states: [WET], z: 1
    add_enemy states: [OIL], z: 2
    assert_equal [103], hover.bitmap.icons
  end

  def test_hidden_for_dead_enemies_and_transparent_pixels
    add_enemy alive: false
    add_enemy alpha: 0
    refute hover.visible
  end

  def test_shows_turns_left_only_beside_states_that_expire
    slime = add_enemy(states: [State.new(15, 'Sleeping', 301, 2), WET])
    slime.state_turns = { 15 => 2, 3 => 3 }
    bitmap = hover.bitmap
    assert_equal [301, 99], bitmap.icons
    assert_equal ['2'], bitmap.texts
    assert_equal 44 + 24 + 8, bitmap.width
  end

  def test_hides_states_without_an_icon
    add_enemy states: [State.new(25, 'DIRTY BANG', 0, 2), WET]
    assert_equal [99], hover.bitmap.icons
  end

  def test_shows_buff_and_debuff_icons_with_turns_left
    slime = add_enemy(states: [])
    slime.buffs = [0, 0, 2, -1, 0, 0, 0, 0]
    slime.buff_turns = { 2 => 3, 3 => 0 }
    bitmap = hover.bitmap
    assert_equal [74, 83], bitmap.icons
    assert_equal ['3', '1'], bitmap.texts
  end

  def test_label_updates_and_resizes_while_hovering
    slime = add_enemy(states: [WET, OIL])
    old = hover.bitmap
    assert_equal 56, old.width
    slime.states = [OIL]
    label = hover
    assert_equal [103], label.bitmap.icons
    assert_equal 32, label.bitmap.width
    assert old.disposed?
  end

  def test_wraps_after_six_icons_and_stays_above_the_pointer
    add_enemy states: [WET] * 7
    label = hover
    assert_equal [6 * 24 + 8, 2 * 24 + 8], [label.bitmap.width, label.bitmap.height]
    assert_equal 150 - 56 - 4, label.y
  end

  def test_icons_keep_a_border_inside_the_box
    add_enemy states: [WET] * 7
    spots = hover.bitmap.spots
    assert_equal [4, 4], spots.first
    assert_equal [64, 28], spots.last # alone on its row, so centred
  end

  def test_label_is_disposed_with_the_scene
    add_enemy
    label = hover
    @scene.terminate
    assert label.disposed?
    assert label.bitmap.disposed?
    assert @scene.terminated
  end
end
