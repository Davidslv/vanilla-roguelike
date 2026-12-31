# frozen_string_literal: true

require 'spec_helper'

# Where experience enters the game (#181).
RSpec.describe 'Experience wiring' do # rubocop:disable RSpec/DescribeClass -- checks EntityFactory and MonsterSystem together
  it 'starts a new player at level 1 with 0 XP' do
    experience = Vanilla::EntityFactory.create_player(0, 0).get_component(:experience)

    expect([experience.level, experience.xp]).to eq([1, 0])
  end

  it 'gives a monster the XP value it was created with' do
    monster = Vanilla::EntityFactory.create_monster('goblin', 0, 0, 10, 1, xp_value: 4)

    expect(monster.get_component(:experience).xp_value).to eq(4)
  end

  it 'makes stronger monster types worth more XP' do
    values = %w[goblin orc troll ogre].map { |type| Vanilla::Systems::MonsterSystem.xp_value(type, 1) }

    expect(values).to eq(values.sort.uniq)
  end

  it 'makes deeper monsters worth more XP' do
    expect(Vanilla::Systems::MonsterSystem.xp_value('goblin', 3))
      .to be > Vanilla::Systems::MonsterSystem.xp_value('goblin', 1)
  end
end
