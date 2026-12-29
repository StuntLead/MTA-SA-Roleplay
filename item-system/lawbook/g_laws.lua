--[[
	The text of the San Andreas Law Book (item 282).

	A law: { number, "name", "description", fine = { from, to }, jail = { from, to }, license = true }
		fine: in dollars. In /arrest a fine is never higher than 100000.
		jail: in minutes.
		license: the officer may take the license.
	Without a fine and without jail it is a rule and not a crime. Up to 60 minutes of jail is a misdemeanor, more is a felony.
	Officers choose these laws in /ticket and /arrest, and can't leave the limits (g_law_rules.lua). A name can't contain ", ".
	Two rules can be added to a crime there (isAddition). With isLowered the lowest punishment doesn't count.
]]

LawBook = {}

LawBook.TITLE = "San Andreas Law Book"

LawBook.PREFACE = [[SAN ANDREAS LAW BOOK
Published by the Government of Los Santos

These are the laws of the State of San Andreas. They are the same for everyone: citizens, visitors, officers and members of the Government.


HOW TO READ THIS BOOK

Click on an article on the left to read it. The search finds a number or a word.

Rule: explains a right or a duty. There is no punishment.
Infraction: a small offence. The punishment is a fine.
Misdemeanor: a crime with a fine, or with a fine and up to one hour in jail. The officer decides.
Felony: a serious crime with a fine and more than one hour in jail.


THE PUNISHMENT

The officer or the court chooses a punishment between the lowest and the highest one in the article. For several crimes at once, the punishments are added together.

Someone who does the same crime again gets a punishment close to the highest one.

(( Officers: /ticket is for infractions, and for misdemeanors when a fine is enough. /arrest is for misdemeanors and felonies. You choose the articles there. ))]]

LawBook.CHAPTERS = {
	{ name = "Rights and general rules", laws = {
		{ 101, "Equal before the law", "The laws in this book are the same for every person in San Andreas. Nobody is above the law because of their money, their job or their name." },
		{ 102, "No punishment without a law", "A person can only be punished for something that was forbidden by law at the moment when they did it." },
		{ 103, "Innocent until proven guilty", "Every person is innocent until their guilt is proven or until they admit it. An arrest is not a proof." },
		{ 104, "Rights after an arrest", "A person who is arrested must be told why. They have the right to remain silent, the right to talk to a lawyer, and the right to medical help if they are hurt." },
		{ 105, "Searching a person or a vehicle", "The police may search a person or a vehicle if the person agrees, after an arrest, with a warrant, or if there is a clear reason to believe that they carry something illegal." },
		{ 106, "Searching a home", "The police may only enter a home with a warrant, if the owner agrees, if somebody inside is in danger, or while they are chasing a suspect who runs into it." },
		{ 107, "Use of force by the police", "An officer may only use as much force as needed. Deadly force is only allowed to protect a life." },
		{ 108, "Name and badge number", "An officer on duty has to tell their name and badge number when somebody asks for it, unless this puts an operation in danger. Undercover officers are an exception." },
		{ 109, "Self-defense", "A person who defends themselves or somebody else against an attack is not guilty, as long as they don't use more force than needed. It ends when the danger is over." },
		{ 110, "Attempt", "Trying to commit a crime is a crime too. The punishment is at most the one of the finished crime, and it can be lower than the lowest one.", isAddition = true, isLowered = true },
		{ 111, "Helping with a crime", "A person who helps with a crime, plans it or pays for it gets the same punishment as the person who does it.", isAddition = true },
		{ 112, "Complaints", "A person who was treated wrongly by an officer or by the Government can make a complaint. A leader of the faction has to look into it." },
	} },
	{ name = "Crimes against people", laws = {
		{ 201, "Murder", "Killing a person on purpose.", fine = { 25000, 100000 }, jail = { 240, 720 } },
		{ 202, "Manslaughter", "Causing the death of a person without wanting it, for example through a fight or careless driving.", fine = { 10000, 40000 }, jail = { 90, 240 } },
		{ 203, "Attempted murder", "Trying to kill a person, who survives.", fine = { 15000, 60000 }, jail = { 120, 360 } },
		{ 204, "Assault", "Hitting or hurting a person without a weapon.", fine = { 1000, 5000 }, jail = { 10, 30 } },
		{ 205, "Assault with a weapon", "Attacking a person with a gun, a knife, a vehicle or any other object that can cause serious injuries.", fine = { 5000, 25000 }, jail = { 60, 150 } },
		{ 206, "Kidnapping", "Taking or holding a person against their will.", fine = { 15000, 50000 }, jail = { 120, 300 } },
		{ 207, "Taking hostages", "Holding one or more people to force somebody else to do something, for example the police or a bank.", fine = { 25000, 80000 }, jail = { 180, 480 } },
		{ 208, "Torture", "Causing strong pain to a person on purpose, to punish them or to make them talk.", fine = { 20000, 60000 }, jail = { 150, 360 } },
		{ 209, "Threats", "Making a person believe that they or their family will be hurt.", fine = { 1000, 5000 }, jail = { 10, 30 } },
		{ 210, "Harassment and stalking", "Following, calling or bothering a person again and again, although they said that it has to stop.", fine = { 1000, 6000 }, jail = { 10, 40 } },
		{ 211, "Reckless endangerment", "Doing something that can easily kill or badly hurt another person, even if nothing happens.", fine = { 5000, 10000 }, jail = { 10, 45 } },
		{ 212, "Not helping an injured person", "Leaving a badly injured person behind without calling 911, although it was possible without danger.", fine = { 500, 3000 } },
		{ 213, "Cruelty to animals", "Hurting or killing an animal without a good reason.", fine = { 500, 5000 }, jail = { 5, 20 } },
		{ 214, "Terrorism", "Using violence, explosives or the threat of them to spread fear in the city or to force the Government to do something.", fine = { 50000, 100000 }, jail = { 720, 1440 } },
	} },
	{ name = "Property and money", laws = {
		{ 301, "Theft", "Taking something that belongs to another person, to keep it.", fine = { 1000, 8000 }, jail = { 10, 40 } },
		{ 302, "Vehicle theft", "Taking or driving a vehicle without the permission of its owner.", fine = { 3000, 15000 }, jail = { 30, 90 } },
		{ 303, "Burglary", "Breaking into a house, a store or another building to commit a crime inside.", fine = { 5000, 20000 }, jail = { 45, 120 } },
		{ 304, "Robbery", "Taking something from a person or a store with violence or with threats.", fine = { 8000, 30000 }, jail = { 60, 180 } },
		{ 305, "Bank robbery", "Robbing a bank, its vault or a money transport.", fine = { 30000, 100000 }, jail = { 240, 600 } },
		{ 306, "Dealing in stolen goods", "Buying, selling or hiding something, although you know that it was stolen.", fine = { 2000, 12000 }, jail = { 20, 60 } },
		{ 307, "Fraud", "Lying to a person or a company to get their money or their property.", fine = { 3000, 25000 }, jail = { 20, 90 } },
		{ 308, "Forgery", "Making or using fake money, licenses, badges, papers or number plates.", fine = { 5000, 30000 }, jail = { 45, 120 } },
		{ 309, "Extortion", "Forcing a person to pay or to give something, with threats or with a secret about them. Protection money is extortion too.", fine = { 8000, 40000 }, jail = { 60, 180 } },
		{ 310, "Money laundering", "Hiding where illegal money comes from, for example through a company, a casino or the bank.", fine = { 15000, 100000 }, jail = { 90, 240 } },
		{ 311, "Tax evasion", "Hiding income or property from the Government to pay less tax.", fine = { 5000, 75000 }, jail = { 15, 60 } },
		{ 312, "Market manipulation", "Spreading false news or using secret information of a company to earn money at the stock exchange.", fine = { 10000, 100000 }, jail = { 30, 120 } },
		{ 313, "Illegal gambling", "Running a casino or games for money without the permission of the Government.", fine = { 5000, 30000 }, jail = { 15, 60 } },
		{ 314, "Business without permission", "Running a business that needs a license or a permit without having one.", fine = { 1000, 10000 } },
	} },
	{ name = "Public order", laws = {
		{ 401, "Trespassing", "Entering or staying on private property, although the owner doesn't allow it.", fine = { 500, 4000 }, jail = { 5, 20 } },
		{ 402, "Entering a restricted area", "Entering an area that is closed to the public, for example the inner parts of a police station, the prison, a runway or a military area.", fine = { 3000, 15000 }, jail = { 20, 60 } },
		{ 403, "Vandalism", "Damaging or painting property that belongs to somebody else or to the city.", fine = { 500, 7500 }, jail = { 5, 25 } },
		{ 404, "Arson", "Setting fire to a building, a vehicle or land.", fine = { 10000, 50000 }, jail = { 90, 240 } },
		{ 405, "Disorderly conduct", "Fighting, shouting or behaving in public in a way that disturbs or scares other people.", fine = { 200, 2000 }, jail = { 5, 15 } },
		{ 406, "Drunk or drugged in public", "Being so drunk or drugged in public that you are a danger to yourself or to others.", fine = { 200, 1500 }, jail = { 5, 15 } },
		{ 407, "Indecent exposure", "Being naked in a public place.", fine = { 300, 2000 }, jail = { 5, 15 } },
		{ 408, "Disturbing the peace", "Loud music, loud vehicles or other noise that disturbs the people around, after a warning.", fine = { 100, 1500 } },
		{ 409, "Illegal gathering", "Not leaving a gathering after the police have clearly ordered everybody to go. Peaceful protests are allowed.", fine = { 500, 4000 }, jail = { 5, 20 } },
		{ 410, "Riot", "Taking part in a group that uses violence against people or property.", fine = { 5000, 25000 }, jail = { 45, 120 } },
		{ 411, "Misuse of 911", "Calling 911 for fun or with a false story.", fine = { 500, 5000 }, jail = { 5, 20 } },
		{ 412, "Blocking emergency services", "Stopping or disturbing police officers, firefighters or paramedics while they work.", fine = { 1000, 8000 }, jail = { 10, 30 } },
		{ 413, "Mask during a crime", "Hiding your face while you commit a crime or run from the police. It is added to the punishment for the crime.", fine = { 1000, 5000 }, jail = { 5, 15 } },
	} },
	{ name = "Police, court and prison", laws = {
		{ 501, "Resisting arrest", "Fighting against or pulling away from an officer who arrests you.", fine = { 1000, 6000 }, jail = { 10, 30 } },
		{ 502, "Fleeing from the police", "Running or driving away after an officer has clearly ordered you to stop.", fine = { 3000, 15000 }, jail = { 20, 60 }, license = true },
		{ 503, "Violence against an officer", "Attacking an officer, a firefighter, a paramedic or a member of the Government because of their work.", fine = { 10000, 40000 }, jail = { 90, 240 } },
		{ 504, "Refusing to identify yourself", "Not telling your real name to an officer who has a reason to ask for it.", fine = { 300, 2500 }, jail = { 5, 15 } },
		{ 505, "Lying to the police or the court", "Telling something false on purpose in an investigation, a report or a trial.", fine = { 1000, 10000 }, jail = { 10, 45 } },
		{ 506, "Destroying evidence", "Hiding, changing or destroying something that shows how a crime happened.", fine = { 3000, 20000 }, jail = { 30, 90 } },
		{ 507, "Pretending to be an officer", "Acting as a police officer, a paramedic or a member of the Government with a uniform, a badge, a vehicle or words.", fine = { 5000, 25000 }, jail = { 45, 120 } },
		{ 508, "Owning police equipment", "Having equipment of the police without permission, for example badges, handcuffs, uniforms or police radios.", fine = { 2000, 12000 }, jail = { 15, 60 } },
		{ 509, "Threatening a witness", "Scaring or paying a person so that they don't talk to the police or the court.", fine = { 8000, 40000 }, jail = { 60, 180 } },
		{ 510, "Escaping", "Escaping from handcuffs, a cell, a prisoner transport or the Federal Prison. The rest of the old sentence stays.", fine = { 5000, 25000 }, jail = { 60, 180 } },
		{ 511, "Helping a prisoner to escape", "Helping a prisoner to escape, or bringing forbidden things into a prison.", fine = { 10000, 50000 }, jail = { 90, 240 } },
		{ 512, "Ignoring a court order", "Not coming to a trial, or not following an order of the court.", fine = { 2000, 15000 }, jail = { 15, 60 } },
		{ 513, "Not paying a ticket", "Not paying a ticket or a fine in time. It is added to the old ticket.", fine = { 500, 5000 } },
	} },
	{ name = "Government and corruption", laws = {
		{ 601, "Bribery", "Offering, giving or taking money or a gift, so that somebody with a public job does something for you or looks away.", fine = { 10000, 60000 }, jail = { 60, 180 } },
		{ 602, "Abuse of power", "Using a public job or a badge for your own advantage, or to hurt somebody.", fine = { 8000, 40000 }, jail = { 45, 150 } },
		{ 603, "Stealing public money", "Taking money, vehicles or equipment that belong to the city or to a faction of the Government.", fine = { 15000, 100000 }, jail = { 90, 240 } },
		{ 604, "Sharing secret information", "Giving secret information of the police or the Government to people who shouldn't have it.", fine = { 5000, 40000 }, jail = { 45, 150 } },
		{ 605, "Election fraud", "Buying votes, voting more than once or changing the result of an election.", fine = { 10000, 60000 }, jail = { 60, 180 } },
	} },
	{ name = "Weapons", laws = {
		{ 701, "Weapon without a license", "Carrying a firearm without a weapon license. The weapon is taken away.", fine = { 3000, 15000 }, jail = { 20, 60 } },
		{ 702, "Wrong way of carrying a weapon", "Showing a firearm in public with only a concealed carry license, or hiding one with only an open carry license.", fine = { 1000, 6000 }, license = true },
		{ 703, "Illegal weapon", "Having a weapon that citizens can't buy legally, for example an automatic weapon without a permit. The weapon is taken away.", fine = { 10000, 40000 }, jail = { 60, 180 } },
		{ 704, "Selling weapons", "Selling or giving weapons or ammunition to others without permission.", fine = { 15000, 80000 }, jail = { 120, 300 } },
		{ 705, "Threatening with a weapon", "Pointing a weapon at a person or showing it to scare them, without a reason of self-defense.", fine = { 3000, 15000 }, jail = { 20, 60 }, license = true },
		{ 706, "Shooting in public", "Firing a weapon in the city without a reason of self-defense. Shooting ranges are an exception.", fine = { 3000, 15000 }, jail = { 20, 60 }, license = true },
		{ 707, "Explosives", "Having, making or using explosives without permission.", fine = { 20000, 80000 }, jail = { 150, 360 } },
	} },
	{ name = "Drugs", laws = {
		{ 801, "Having drugs", "Carrying a small amount of illegal drugs for yourself. The drugs are taken away.", fine = { 1000, 7500 }, jail = { 10, 30 } },
		{ 802, "Having many drugs", "Carrying so many illegal drugs that they can't be only for yourself. The drugs are taken away.", fine = { 5000, 30000 }, jail = { 45, 120 } },
		{ 803, "Selling drugs", "Selling, giving or transporting illegal drugs.", fine = { 10000, 60000 }, jail = { 60, 180 } },
		{ 804, "Making drugs", "Growing or making illegal drugs, or having a place for it.", fine = { 15000, 75000 }, jail = { 90, 240 } },
		{ 805, "Alcohol to minors", "Selling or giving alcohol to a person under 21.", fine = { 500, 5000 } },
	} },
	{ name = "Traffic", laws = {
		{ 901, "Speeding", "Driving faster than the speed limit. The limits are in the Los Santos Highway Code and at the speed cameras.", fine = { 200, 5000 }, license = true },
		{ 902, "Reckless driving", "Driving in a way that puts other people or their property in danger.", fine = { 1000, 8000 }, license = true },
		{ 903, "Driving drunk or drugged", "Driving a vehicle under the influence of alcohol or drugs.", fine = { 2000, 8000 }, jail = { 5, 30 }, license = true },
		{ 904, "Driving without a license", "Driving a vehicle without the right license for it, or although the license was taken away.", fine = { 1000, 6000 }, jail = { 5, 20 } },
		{ 905, "Leaving an accident", "Driving away after an accident without helping, waiting or giving your name.", fine = { 1000, 10000 }, jail = { 10, 45 }, license = true },
		{ 906, "Illegal street racing", "Taking part in a race on public roads or organizing one.", fine = { 5000, 15000 }, jail = { 10, 30 }, license = true },
		{ 907, "Illegal parking", "Parking where it isn't allowed, or blocking a road, an entrance or a fire station. The vehicle can be towed.", fine = { 100, 2000 } },
		{ 908, "Not yielding to emergency vehicles", "Not making way for a vehicle with a siren.", fine = { 500, 1500 } },
		{ 909, "Illegal window tint", "Windows that are too dark. Front window: no tint. Front side windows: at most 35%. The windows in the back are free.", fine = { 5000, 10000 } },
		{ 910, "Nitrous oxide", "Having nitrous oxide in a vehicle on public roads.", fine = { 500, 4500 } },
		{ 911, "Missing or false number plate", "Driving without a plate that can be read, or with a plate that belongs to another vehicle.", fine = { 1000, 8000 }, jail = { 5, 20 } },
		{ 912, "Illegal sirens and strobe lights", "Having or using sirens or strobe lights without being an emergency service.", fine = { 2000, 10000 } },
		{ 913, "Vehicle not made for the road", "Driving a vehicle on public roads that isn't allowed there, for example a go-kart.", fine = { 2000, 6000 } },
		{ 914, "Driving without lights", "Driving at night or in bad weather without lights.", fine = { 100, 1000 } },
		{ 915, "No seat belt or helmet", "Driving a car without a seat belt or a motorcycle without a helmet.", fine = { 100, 800 } },
		{ 916, "Not paying the toll", "Passing a toll gate without paying.", fine = { 200, 2000 } },
	} },
	{ name = "Air and water", laws = {
		{ 1001, "Flying without a license", "Flying an aircraft without a pilot license for it.", fine = { 5000, 25000 }, jail = { 20, 60 } },
		{ 1002, "Dangerous flying", "Flying too low over the city, close to buildings or in a way that puts people in danger.", fine = { 5000, 20000 }, jail = { 15, 60 }, license = true },
		{ 1003, "Closed airspace", "Flying over an area that is closed for aircraft, for example the Federal Prison or an area that the police have closed.", fine = { 5000, 30000 }, jail = { 20, 60 }, license = true },
		{ 1004, "Landing in a forbidden place", "Landing an aircraft on a road, a roof or another place without permission. Emergencies are an exception.", fine = { 1500, 10000 }, license = true },
		{ 1005, "Driving a boat without a license", "Driving a boat without a boat license.", fine = { 1000, 6000 }, jail = { 5, 20 } },
		{ 1006, "Dangerous boat driving", "Driving a boat too fast near a harbor, swimmers or other boats.", fine = { 1000, 6000 }, license = true },
	} },
}
