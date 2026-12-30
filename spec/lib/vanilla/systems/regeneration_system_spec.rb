# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Systems::RegenerationSystem do
  let(:world) { instance_double(Vanilla::World, subscribe: nil, emit_event: nil) }
  let(:system) { described_class.new(world) }
  let(:health) { Vanilla::Components::HealthComponent.new(max_health: 100, current_health: 50) }
  let(:nutrition) { Vanilla::Components::NutritionComponent.new(food_left: 100) }
  let(:player) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.add_tag(:player)
      e.add_component(health)
      e.add_component(nutrition)
      e.add_component(Vanilla::Components::RegenerationComponent.new)
    end
  end

  before do
    allow(world).to receive(:query_entities).with([:regeneration, :health]).and_return([player])
    allow(world).to receive(:get_entity).with(player.id).and_return(player)
  end

  def turns(count)
    count.times { |i| system.handle_event(:turn_ended, { turn: i + 1 }) }
  end

  it 'listens for turn_ended and damage' do
    system
    [:turn_ended, :combat_damage, :starvation_damage].each do |event_type|
      expect(world).to have_received(:subscribe).with(event_type, system)
    end
  end

  it 'heals 1 HP after 8 turns' do
    turns(7)
    expect(health.current_health).to eq(50)

    turns(1)
    expect(health.current_health).to eq(51)
    expect(world).to have_received(:emit_event)
      .with(:health_regenerated, { entity_id: player.id, amount: 1, current_health: 51 })
  end

  it 'keeps healing 1 HP every 8 turns' do
    turns(24)

    expect(health.current_health).to eq(53)
  end

  it 'starts the 8 turns again when the player is hit' do
    turns(6)
    system.handle_event(:combat_damage, { target_id: player.id, damage: 3 })
    turns(7)
    expect(health.current_health).to eq(50)

    turns(1)
    expect(health.current_health).to eq(51)
  end

  it 'ignores damage to someone else' do
    allow(world).to receive(:get_entity).with('monster').and_return(nil)
    turns(6)
    system.handle_event(:combat_damage, { target_id: 'monster', damage: 3 })
    turns(2)

    expect(health.current_health).to eq(51)
  end

  it 'never heals past max HP' do
    health.current_health = 100

    turns(8)

    expect(health.current_health).to eq(100)
    expect(world).not_to have_received(:emit_event)
  end

  it 'does not heal while starving' do
    nutrition.food_left = 0

    turns(16)

    expect(health.current_health).to eq(50)
  end

  it 'starts the 8 turns again after starvation damage' do
    turns(6)
    system.handle_event(:starvation_damage, { entity_id: player.id, damage: 2, current_health: 48 })
    turns(2)

    expect(health.current_health).to eq(50)
  end
end
