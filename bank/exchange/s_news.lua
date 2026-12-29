-- The headlines of the stock exchange. Each company has good and bad ones, and some fit everywhere (%s is the company).

local BRANDS = {
	SPRK = { good = { "Doctors shocked: Sprunk is slightly healthier than gasoline", "New Sprunk flavour 'Extra Green' sold out within an hour" }, bad = { "Sprunk recalls 40,000 cans because they glow in the dark", "Study: Sprunk removes rust, paint and teeth" } },
	ECOL = { good = { "eCola wins the taste test, the others weren't invited", "eCola machines to be put into every school, prison and church" }, bad = { "eCola's secret recipe leaked: it is just sugar", "Angry crowd pours eCola into the river, the fish can't sleep" } },
	CLUK = { good = { "Cluckin' Bell's new bucket is so big it needs a number plate", "Cluckin' Bell opens a drive-through for helicopters" }, bad = { "Chickens escape from the Cluckin' Bell factory, still at large", "Lab finds real chicken in a Cluckin' Bell burger, customers feel cheated" } },
	BURG = { good = { "Burger Shot's 'Heart Stopper' burger breaks every record", "Burger Shot hires a real chef by mistake, sales explode" }, bad = { "Burger Shot patty from 1992 found, still fresh", "Health office closes a Burger Shot after losing two inspectors" } },
	WSPC = { good = { "Well Stacked Pizza now delivers in under 90 seconds, traffic police worried", "Well Stacked Pizza invents the pizza with a pizza on top" }, bad = { "Well Stacked Pizza driver delivers to the wrong city for a week", "Pineapple scandal: Well Stacked Pizza boss admits everything" } },
	PFIS = { good = { "Pfister Comet sold out, dentists furious", "Pfister wins the 24 hours race although the driver was asleep" }, bad = { "Pfister calls back 9,000 cars: the horn starts the engine of the neighbour", "Pfister boss seen in a Maibatsu" } },
	GROT = { good = { "New Grotti is so fast that it arrives before it is paid", "Vinewood star buys eleven Grottis, one for each mood" }, bad = { "Grotti admits that the red paint doesn't make it faster", "Another Grotti burns down, owner calls it 'a feature'" } },
	MAIB = { good = { "Maibatsu Monstrosity named car of the year by the oil industry", "Maibatsu sells its millionth car, somebody finally found reverse" }, bad = { "Maibatsu Monstrosity doesn't fit into the state of San Andreas", "Maibatsu airbags open only on Tuesdays" } },
	XOOM = { good = { "Xoomer finds oil under a kindergarten, children thrilled", "Traffic jam of the century: Xoomer thanks everybody" }, bad = { "Xoomer tanker lost, last seen in a swimming pool", "Xoomer sold water for two days, nobody noticed at first" } },
	TRFN = { good = { "Hydraulics now allowed at weddings, TransFender hires 200 people", "TransFender sells a spoiler that is bigger than the car" }, bad = { "TransFender paints 300 cars pink by accident", "Lowrider jumps over a bridge, TransFender denies everything" } },
	AMMU = { good = { "Ammu-Nation's 'buy two, get a bazooka' weekend was a hit", "Zombie rumours: people stand in line at Ammu-Nation" }, bad = { "Peaceful week in Los Santos ruins Ammu-Nation's numbers", "Ammu-Nation shooting range closed, everybody missed" } },
	DSAX = { good = { "Didier Sachs shows a $9,000 T-shirt, sold out in a minute", "Mafia wedding season: Didier Sachs works day and night" }, bad = { "Didier Sachs suit shrinks in the rain, seven funerals ruined", "Didier Sachs says 'poor people smell', apologises to nobody" } },
	VICT = { good = { "Everybody wants to be a Victim: new collection sold out", "Victim opens its biggest store, police send flowers" }, bad = { "Victim sued by a man who became one", "Victim jeans fall apart on the catwalk, critics call it art" } },
	PROL = { good = { "ProLaps shoes help a man to outrun the police, orders triple", "Grove Street basketball team signs with ProLaps" }, bad = { "ProLaps shoes squeak so loud that burglars complain", "ProLaps star seen on the sofa for the third month" } },
	BNCO = { good = { "Second-hand is cool again: Binco full for the first time", "Vinewood star wears Binco by mistake, fashion world copies it" }, bad = { "Binco shirt survives only one wash, experts expected none", "Binco finds the previous owner's lunch in 5,000 jackets" } },
	FRUT = { good = { "Fruit Computers removes one more button, fans in tears", "People sleep in front of the Fruit store for a new cable" }, bad = { "New Fruit phone bends, breaks and judges its owner", "Fruit Computers' cloud was just a guy called Kevin" } },
	WHIZ = { good = { "Whiz has a signal in the desert, cows start to call", "Whiz sells unlimited minutes, limited to 100" }, bad = { "Whiz network down, families forced to talk", "Whiz sends one customer everybody's bill" } },
	WEAZ = { good = { "Weazel News reports a car chase for nine hours, best ratings ever", "Weazel News was right about something, viewers amazed" }, bad = { "Weazel News anchor reads the weather of the wrong planet", "Weazel News helicopter follows itself for an hour" } },
	RALS = { good = { "Radio Los Santos plays one song without advertisement, city in tears of joy", "Radio Los Santos is number one in every lowrider" }, bad = { "Radio Los Santos moderator falls asleep, best show of the year", "Radio Los Santos sends six hours of silence, some liked it" } },
	VINE = { good = { "'Badder Cop 7' makes more money than the real police", "Vinewood Studios turns a parking ticket into a blockbuster" }, bad = { "Vinewood film flops, even the director left early", "Stuntman demands more money than the star, Vinewood Studios in panic" } },
}

local ANY = {
	good = { "%s makes more money than expected, boss buys a second yacht", "Rumours about a big deal: everybody wants %s", "%s fires its worst manager, the shares jump", "Investor buys %s because he liked the logo" },
	bad = { "%s boss disappears with the coffee money", "Tax office visits %s with a truck", "%s loses its numbers, literally", "Workers of %s on strike: 'the chairs are too hard'" },
}

local SECTORS = {
	food = { good = { "Heat wave: Los Santos eats and drinks like never before", "New law makes lunch two hours long" }, bad = { "Yoga trend: thousands of people stop eating fast food", "Kitchen inspectors get flashlights" } },
	motors = { good = { "City builds more roads, nobody knows where to", "Bus drivers on strike: everybody needs a car" }, bad = { "Experts tell people to walk, the car industry is shocked", "Speed cameras everywhere: driving isn't fun any more" } },
	style = { good = { "Fashion week begins: look good or stay at home", "Tourists storm the shops of Rodeo" }, bad = { "Trend of the summer: wearing nothing", "Rodeo closed for two days because of a lost dog" } },
	media = { good = { "Rain in Los Santos: everybody stays at home with a screen", "People look at their phones 400 times a day, a new record" }, bad = { "Blackout: people discover the sun", "Parents take the phones away, teenagers in shock" } },
}

-- A headline for a company, or for a whole sector
function Exchange.getHeadline(brand, isGood)
	local side = isGood and "good" or "bad"
	local own = BRANDS[brand.id] and BRANDS[brand.id][side]
	if own and math.random(3) > 1 then
		return own[math.random(#own)]
	end
	return (ANY[side][math.random(#ANY[side])]:gsub("%%s", function() return brand.name end))
end

function Exchange.getSectorHeadline(sector, isGood)
	local list = SECTORS[sector.id][isGood and "good" or "bad"]
	return list[math.random(#list)]
end
