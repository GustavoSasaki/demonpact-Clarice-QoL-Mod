# A small fake map to walk on. '#' is a wall, 'P' the player, 'N' a person,
# '-' a counter, 'D' a doorway that triggers when stepped on.
require_relative 'event_helper'

FakeEvent = Struct.new(:x, :y, :trigger, :solid) do
  def normal_priority?; solid; end
end

class FakeMap
  attr_reader :events, :interpreter
  attr_accessor :display_x, :display_y, :map_id, :disable_dash, :running

  def initialize(rows)
    @rows, @events = rows, []
    @display_x = @display_y = 0
    @map_id = 1
    map = self
    @interpreter = Object.new
    @interpreter.define_singleton_method(:running?) { map.running }
    rows.each_with_index do |row, y|
      row.chars.each_with_index do |c, x|
        @events << FakeEvent.new(x, y, 0, true) if c == 'N'
        @events << FakeEvent.new(x, y, 1, false) if c == 'D'
      end
    end
  end

  def find(char)
    y = @rows.index { |r| r.include?(char) }
    [@rows[y].index(char), y]
  end

  def round_x_with_direction(x, d); x + (d == 6 ? 1 : d == 4 ? -1 : 0); end
  def round_y_with_direction(y, d); y + (d == 2 ? 1 : d == 8 ? -1 : 0); end
  def round_x(x); x; end
  def round_y(y); y; end
  def events_xy(x, y); @events.select { |e| e.x == x && e.y == y }; end
  def counter?(x, y); tile(x, y) == '-'; end
  def disable_dash?; disable_dash; end

  def tile(x, y)
    y >= 0 && x >= 0 && @rows[y] && @rows[y][x] || '#'
  end

  def open?(x, y)
    !['#', '-', 'N'].include?(tile(x, y))
  end
end

class WalkTestCase < EventTestCase
  attr_reader :player

  def setup
    super
    Fake.reset
    Fake.window = 0
    Input.update
    Fake.window = 1
  end

  def build(*rows)
    $game_map = FakeMap.new(rows)
    @player = Game_Player.new
    @player.place(*$game_map.find('P'))
  end

  # One frame with the pointer over a map tile.
  def frame(tile = nil, button = 1)
    Fake.cursor = tile ? [tile[0] * 32 + 5, tile[1] * 32 + 5] : [0, 0]
    Fake.keys = tile ? { button => true } : {}
    Input.update
    @player.move_by_input
  end

  def click(x, y)
    frame [x, y]
    20.times { frame }
  end

  def position
    [player.x, player.y]
  end
end
