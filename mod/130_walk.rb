#==============================================================================
# Click to walk, and dash while Caps Lock is on
#==============================================================================
class Game_Player
  STEPS = [2, 4, 6, 8]
  SEARCH_LIMIT = 10000

  unless method_defined?(:walk_base_move_by_input)
    alias walk_base_move_by_input move_by_input
    alias walk_base_action check_action_event
    alias walk_base_vehicle get_on_off_vehicle
    alias walk_base_dash dash?
  end

  def move_by_input
    walk_stop if walk_interrupted?
    walk_start if Mouse.click?(:left) && walk_allowed? && movable?
    walk_step if @walk_path && movable?
    walk_base_move_by_input
  end

  # A click on the map means "go there", not "use what is in front of me".
  def check_action_event
    return false if Mouse.click?(:left)
    walk_base_action
  end

  def get_on_off_vehicle
    return false if Mouse.click?(:left)
    walk_base_vehicle
  end

  def dash?
    return true if walk_base_dash
    return false if @move_route_forcing || $game_map.disable_dash? || vehicle
    SecretKeyboard.caps_lock?
  end

  def walk_allowed?
    !$game_map.interpreter.running? && !vehicle
  end

  def walk_interrupted?
    Input.dir4 > 0 || Input.trigger?(:B) || !walk_allowed? ||
      (@walk_path && @walk_map != $game_map.map_id)
  end

  def walk_stop
    @walk_path = nil
  end

  def walk_start
    x = $game_map.round_x(($game_map.display_x + Mouse.x / 32.0).floor)
    y = $game_map.round_y(($game_map.display_y + Mouse.y / 32.0).floor)
    @walk_target = [x, y]
    @walk_map = $game_map.map_id
    @walk_path = walk_route(x, y)
  end

  def walk_step
    return walk_arrive if @walk_path.empty?
    move_straight(@walk_path.shift)
    # Someone stepped into the way: look for another route.
    @walk_path = walk_route(*@walk_target) unless @move_succeed
  end

  def walk_arrive
    walk_stop
    tx, ty = @walk_target
    side = STEPS.find do |d|
      near = [$game_map.round_x_with_direction(@x, d),
              $game_map.round_y_with_direction(@y, d)]
      far = [$game_map.round_x_with_direction(near[0], d),
             $game_map.round_y_with_direction(near[1], d)]
      near == @walk_target || (far == @walk_target && $game_map.counter?(*near))
    end
    set_direction(side) if side
    walk_base_action unless $game_map.events_xy(tx, ty).empty?
  end

  # Shortest list of directions to the tile. A tile that can't be stood on
  # (a person, an object, a wall) is walked up to instead. nil if unreachable.
  def walk_route(tx, ty)
    start = [@x, @y]
    routes = { start => [] }
    queue = [start]
    beside = nil
    until queue.empty? || routes.size > SEARCH_LIMIT
      from = queue.shift
      return routes[from] if from == [tx, ty]
      beside ||= routes[from] if walk_reaches?(from, tx, ty)
      STEPS.each do |d|
        to = [$game_map.round_x_with_direction(from[0], d),
              $game_map.round_y_with_direction(from[1], d)]
        next if routes[to] || !passable?(from[0], from[1], d)
        # Don't cross doorways and traps on the way somewhere else.
        next if to != [tx, ty] && walk_trigger_at?(*to)
        routes[to] = routes[from] + [d]
        queue << to
      end
    end
    beside && beside.dup
  end

  # Whether the target can be used from this tile.
  def walk_reaches?(from, tx, ty)
    STEPS.any? do |d|
      x = $game_map.round_x_with_direction(from[0], d)
      y = $game_map.round_y_with_direction(from[1], d)
      next true if x == tx && y == ty
      $game_map.counter?(x, y) &&
        $game_map.round_x_with_direction(x, d) == tx &&
        $game_map.round_y_with_direction(y, d) == ty
    end
  end

  def walk_trigger_at?(x, y)
    $game_map.events_xy(x, y).any? do |event|
      [1, 2].include?(event.trigger) && !event.normal_priority?
    end
  end
end
