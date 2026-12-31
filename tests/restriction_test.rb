require_relative 'event_helper'

class RestrictionTest < EventTestCase
  def setup
    super
    SecretCodes::CODES.each { |code| SecretCodes.discover(code) }
  end

  def reason(code)
    SecretCodes.locked_reason(code)
  end

  def test_nothing_is_locked_on_a_new_game
    assert_equal [], SecretCodes::CODES.select { |c| reason(c) }
  end

  def test_an_applied_code_is_locked_as_active
    $game_system.active_codes['sOCKs'] = true
    assert_equal 'active', reason('sOCKs')
  end

  def test_codes_the_game_already_knows_are_on_show_as_active
    $game_switches[67] = $game_switches[62] = true
    $game_variables[63] = 1
    assert_equal %w[active active active], %w[BLOOD gH0STT eeZZZ].map { |c| reason(c) }
  end

  def test_start_only_codes_after_the_start
    $game_switches[1] = true
    %w[BLOOD gH0STT fl0ppy].each { |c| assert_equal 'new game only', reason(c) }
    assert_nil reason('ENGAGE')
  end

  def test_party_members_block_clashing_codes
    $game_party.add_actor(24)
    assert_equal 'Save-chan is in the party', reason('gH0STT')
    assert_equal 'Save-chan is in the party', reason('ENGAGE')
  end

  def test_walking_through_walls_blocks_clashing_codes
    $game_switches[62] = true
    assert_equal 'you can walk through walls', reason('fl0ppy')
    assert_equal 'you can walk through walls', reason('ENGAGE')
  end

  def test_ticking_one_locks_the_codes_that_clash
    assert SecretCodes.toggle('gH0STT')
    assert_equal 'clashes with gH0STT', reason('fl0ppy')
    assert_equal 'clashes with gH0STT', reason('ENGAGE')
    refute SecretCodes.toggle('fl0ppy')
    assert SecretCodes.toggle('gH0STT'), 'can be unticked again'
    assert_nil reason('fl0ppy')
  end

  def test_ticks_are_remembered_on_a_new_game
    SecretCodes.toggle('PENgin')
    new_game
    SecretStore.reload
    assert SecretCodes.ticked?('PENgin')
  end

  def test_apply_takes_ticked_codes_that_are_not_locked
    %w[sOCKs BLOOD PENgin].each { |c| SecretCodes.toggle(c) }
    $game_switches[1] = true
    assert_equal %w[PENgin sOCKs], SecretCodes.to_apply
  end
end
