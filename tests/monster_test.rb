require_relative 'event_helper'

module RPG
  class BaseItem
    class Feature; attr_reader :code, :data_id, :value; end
  end
  class Enemy < BaseItem
    class DropItem; end
    class Action; end
    attr_reader :features, :battler_name
  end
end

# The rule for telling monsters from people, checked against the real enemies.
class MonsterTest < Minitest::Test
  def monster?(id)
    feature = GameData.load('Enemies')[id].features.find do |f|
      f.code == 11 && f.data_id == 12
    end
    Scene_Battle.monster_rate?(feature ? feature.value : 1.0)
  end

  def test_abominations_are_monsters
    [34, 35, 36, 70, 117].each { |id| assert monster?(id), id.to_s }
  end

  def test_every_monster_form_belongs_to_a_real_enemy
    names = GameData.load('Enemies').compact.map(&:battler_name)
    assert_equal [], (Scene_Battle::MONSTER_FORMS + Scene_Battle::NEITHER) - names
  end

  def test_masochists_are_people_even_though_the_stick_hurts_them
    enemies = GameData.load('Enemies')
    (20..28).each do |id|
      name = enemies[id].battler_name
      refute Scene_Battle.monster?(name, 9.99), name
    end
    assert Scene_Battle.monster?(enemies[34].battler_name, 9.99)
    assert Scene_Battle.monster?('zack', 1.0)
  end

  def test_people_are_not
    [1, 6, 42, 89].each { |id| refute monster?(id), id.to_s }
  end
end
