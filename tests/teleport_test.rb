require_relative 'event_helper'

# T and P together on the map use Yui's TELEPORT skill (actor 18, skill 148).
class TeleportTest < EventTestCase
  Yui = Struct.new(:id, :learned, :usable, :paid) do
    def skill_learn?(_skill); learned; end
    def usable?(_skill); usable; end
    def pay_skill_cost(_skill); self.paid += 1; end
  end

  def setup
    super
    Fake.reset
    $game_actors[18] = @yui = Yui.new(18, true, true, 0)
    $game_party.add_actor(18)
    $game_temp = @temp = Struct.new(:reserved) do
      def reserve_common_event(id); reserved << id; end
    end.new([])
    interpreter = Struct.new(:running?).new(false)
    $game_map = @map_data = Struct.new(:interpreter).new(interpreter)
    @map = Scene_Map.new
  end

  def frame(*letters)
    Fake.keys = Hash[letters.map { |l| [l.ord, true] }]
    @map.update
  end

  def test_t_and_p_together_use_the_teleport
    frame 'T', 'P'
    assert_equal [55], @temp.reserved
    assert_equal 1, @yui.paid
  end

  def test_the_keys_can_go_down_one_after_the_other
    frame 'T'
    frame 'T', 'P'
    assert_equal [55], @temp.reserved
  end

  def test_holding_them_uses_it_once
    frame 'T', 'P'
    frame 'T', 'P'
    assert_equal [55], @temp.reserved
  end

  def test_one_key_alone_does_nothing
    frame 'T'
    frame 'P'
    assert_equal [], @temp.reserved
  end

  def assert_refused
    frame 'T', 'P'
    assert_equal [], @temp.reserved
  end

  def test_needs_the_skill
    @yui.learned = false
    assert_refused
  end

  def test_needs_yui_in_the_party
    $game_party.remove_actor(18)
    assert_refused
  end

  def test_needs_yui_able_to_use_it
    @yui.usable = false
    assert_refused
  end

  def test_not_during_an_event
    @map_data.interpreter = Struct.new(:running?).new(true)
    assert_refused
  end

  def test_not_while_a_message_is_showing
    $game_message = Struct.new(:busy?).new(true)
    assert_refused
  end
end
