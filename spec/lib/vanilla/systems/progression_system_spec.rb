# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Systems::ProgressionSystem do
  let(:world) { instance_double(Vanilla::World, subscribe: nil, emit_event: nil) }
  let(:system) { described_class.new(world) }
  let(:experience) { Vanilla::Components::ExperienceComponent.new }
  let(:player) { Vanilla::Entities::Entity.new.tap { |e| e.add_component(experience) } }

  before { allow(world).to receive(:get_entity).with(player.id).and_return(player) }

  def gain(xp)
    system.handle_event(:experience_gained, { killer_id: player.id, victim_id: 'monster', xp: xp })
  end

  it 'listens for experience_gained' do
    system
    expect(world).to have_received(:subscribe).with(:experience_gained, system)
  end

  it 'adds the XP to the killer' do
    gain(4)

    expect([experience.level, experience.xp]).to eq([1, 4])
  end

  it 'reaches level 2 at 10 XP' do
    gain(10)

    expect(experience.level).to eq(2)
    expect(world).to have_received(:emit_event).with(:level_up, { entity_id: player.id, level: 2 })
  end

  it 'reaches level 3 at 30 XP over several kills' do
    gain(10)
    gain(20)

    expect([experience.level, experience.xp]).to eq([3, 30])
  end

  it 'can gain two levels from one big kill' do
    gain(25)

    expect(experience.level).to eq(3)
    expect(world).to have_received(:emit_event).with(:level_up, { entity_id: player.id, level: 2 }).ordered
    expect(world).to have_received(:emit_event).with(:level_up, { entity_id: player.id, level: 3 }).ordered
  end

  it 'does not level up below the threshold' do
    gain(9)

    expect(experience.level).to eq(1)
    expect(world).not_to have_received(:emit_event)
  end

  it 'ignores a killer without experience' do
    monster = Vanilla::Entities::Entity.new
    allow(world).to receive(:get_entity).with(monster.id).and_return(monster)

    expect { system.handle_event(:experience_gained, { killer_id: monster.id, victim_id: 'x', xp: 50 }) }
      .not_to raise_error
  end

  describe 'stat gains (#183)' do
    let(:health) { Vanilla::Components::HealthComponent.new(max_health: 100, current_health: 50) }
    let(:combat) { Vanilla::Components::CombatComponent.new(attack_power: 10, defense: 2) }

    before do
      player.add_component(health)
      player.add_component(combat)
    end

    def stats
      [health.max_health, health.current_health, combat.attack_power, combat.defense]
    end

    it 'at level 2 gives +10 max HP, heals 10, +1 attack and +1 defense' do
      gain(10)

      expect(stats).to eq([110, 60, 11, 3])
    end

    it 'at level 3 gives HP and attack but no defense (odd level)' do
      gain(20)

      expect(stats).to eq([120, 70, 12, 3])
    end

    it 'at level 4 gives defense again (even level)' do
      gain(40)

      expect(stats).to eq([130, 80, 13, 4])
    end

    it 'never heals past the new max HP' do
      health.current_health = 100

      gain(10)

      expect([health.max_health, health.current_health]).to eq([110, 110])
    end

    it 'still levels an entity with no health or combat' do
      player.remove_component(:health)
      player.remove_component(:combat)

      gain(10)

      expect(experience.level).to eq(2)
    end
  end
end
