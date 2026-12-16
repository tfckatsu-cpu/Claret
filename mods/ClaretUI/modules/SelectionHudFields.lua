-- Display order and availability of the selection HUD metrics.
Fields = {
    { key = 'count', group = 'summary', color = 'hudValue' },
    { key = 'health', caption = 'hp', group = 'summary', color = 'hudHealth' },
    { key = 'shield', group = 'summary', color = 'hudShield' },
    { key = 'buildPower', group = 'summary', color = 'hudValue' },
    { key = 'massRate', group = 'resources', color = 'hudMass', rate = true },
    { key = 'energyRate', group = 'resources', color = 'hudEnergy', rate = true },
    { key = 'massCost', caption = 'mass', group = 'cost', color = 'hudMass' },
    { key = 'energyCost', caption = 'energy', group = 'cost', color = 'hudEnergy' },
    { key = 'massKilled', caption = 'destroyed', group = 'results', color = 'hudDamage' },
    { key = 'massReclaimed', caption = 'reclaimed', group = 'results', color = 'hudMass' },
}
