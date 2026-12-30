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
end
