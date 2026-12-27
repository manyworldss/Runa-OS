import Foundation

/// Mostly one thing each, said the way people talk (the owner, Dec 26: "it's always looking for a
/// list... Not everything is a list. Not everything requires a date and a time. It's just
/// something you got to do."). The first 70 (`cases`) were nearly all lists, so they couldn't
/// show this. Made up. The phone puts a full stop where you take a breath, so these have them too.
///
/// Same day as the others: Thursday, December 24, 2026, 10 in the morning.
let plain: [Said] = [
    // One thing.
    Said(text: "Call my mom and ask her about Christmas.", want: [.init("call mom")]),
    Said(text: "I need to go to the store and get some milk.", want: [.init("milk")]),
    Said(text: "Figure out what's going on with my car insurance because they charged me twice.", want: [.init("car insurance")]),
    Said(text: "Talk to Sam about Friday's meeting.", want: [.init("talk sam meeting")]),
    Said(text: "Clean and organize the garage.", want: [.init("clean garage")]),
    Said(text: "Finish the slides. The ones for the design review.", want: [.init("slides")]),
    Said(text: "Look into flights, maybe hotels too, for spring break.", want: [.init("flights")]),
    Said(text: "I gotta get my oil changed at some point.", want: [.init("oil changed")]),
    Said(text: "Remember to ask Priya if she still has my charger, the white one.", want: [.init("ask priya charger")]),
    Said(text: "Put the new filter in. The one under the sink.", want: [.init("filter")]),
    Said(text: "Learn how to use the new camera.", want: [.init("learn camera")]),
    Said(text: "Email Jordan, he never got back to me about the apartment.", want: [.init("email jordan")]),
    Said(text: "So I was thinking I should probably start going through all those boxes in the closet.", want: [.init("boxes")]),
    Said(text: "Print out the forms and sign them and mail them back.", want: [.init("forms")]),
    Said(text: "Wash the car before my parents get here.", want: [.init("wash car")]),
    Said(text: "Find a good place for dinner, somewhere that's not too loud.", want: [.init("place dinner")]),
    Said(text: "Get the drill from the garage and bring it to Theo's.", want: [.init("drill")]),
    Said(text: "Return the shoes. They're too small.", want: [.init("return shoes")]),
    Said(text: "Um I don't know, do something about the leaky faucet.", want: [.init("faucet")]),
    Said(text: "Set up the new router and make sure the TV connects.", want: [.init("set router")]),
    Said(text: "Drop off the library books tomorrow, they're in the trunk.", want: [.init("library books", "Fri 25")]),
    Said(text: "Buy a present for Maya, something for her new kitchen, by Saturday.", want: [.init("present maya", "Sat 26")]),
    Said(text: "Write down everything I spent on the trip.", want: [.init("write spent trip")]),
    Said(text: "Back up my laptop before I update it.", want: [.init("back laptop")]),
    // One thing, and how they feel about it (the owner, Dec 27, with other names).
    Said(text: "I have to apply to State College by September 4th. This is a tough task.", want: [.init("apply state college", "Sat 4")]),
    Said(text: "Um, so I have to finish my application by January 15th. It's going to be a hard one.", want: [.init("finish application", "Fri 15")]),
    Said(text: "Clean out the garage. That'll take all day.", want: [.init("garage")]),
    Said(text: "Renew my passport by March 3rd, this one's important.", want: [.init("renew passport", "Wed 3")]),
    Said(text: "I have a paper due Friday. It's a big one.", want: [.init("paper", "Fri 25")]),
    // They said it's a list, and then things to do.
    Said(text: "Here's my list. Call the bank. Get the oil changed. Email my advisor.", want: [.init("call bank"), .init("oil changed"), .init("email advisor")]),
    // More than one, said clearly.
    Said(text: "Call the bank. Also I need to take the trash out.", want: [.init("call bank"), .init("trash")]),
    Said(text: "Water the plants, feed the cat, and lock the back door.", want: [.init("water plants"), .init("feed cat"), .init("lock door")]),
    Said(text: "Email Jordan and pick up the dry cleaning.", want: [.init("email jordan"), .init("dry cleaning")]),
    Said(text: "I need to pay rent and I also need to fix my bike.", want: [.init("pay rent"), .init("fix bike")]),
    Said(text: "Finish the report, then go to the gym.", want: [.init("finish report"), .init("gym")]),
    Said(text: "Laundry. Dishes. Groceries.", want: [.init("laundry"), .init("dishes"), .init("groceries")]),

    // Kept aside until the change was done.
    Said(text: "Go by the post office and mail Grandma's package.", want: [.init("package")], kept: true),
    Said(text: "Ask my landlord about the heat and whether he's fixing the window.", want: [.init("ask landlord heat")], kept: true),
    Said(text: "Replace the batteries in the smoke detector, it keeps beeping.", want: [.init("batteries smoke detector")], kept: true),
    Said(text: "I want to read that book Chris gave me.", want: [.init("read book chris")], kept: true),
    Said(text: "Take the winter coats to the cleaners. And the blue blanket.", want: [.init("coats cleaners")], kept: true),
    Said(text: "Sort out my desk, it's a mess.", want: [.init("sort desk")], kept: true),
    Said(text: "Check if the library has the second one in the series.", want: [.init("library")], kept: true),
    Said(text: "Make a plan for the garden, like what goes where.", want: [.init("plan garden")], kept: true),
    Said(text: "Let Dana know I can't make it Saturday.", want: [.init("dana know")], kept: true),
    Said(text: "Get the bike out of storage and pump up the tires.", want: [.init("bike")], kept: true),
    Said(text: "Cancel that subscription, the one for the meal kits.", want: [.init("cancel subscription")], kept: true),
    Said(text: "Thank Theo for helping me move.", want: [.init("thank theo")], kept: true),
    Said(text: "Look up how to get a stain out of wool.", want: [.init("stain wool")], kept: true),
    Said(text: "Take a picture of the meter and text it to the landlord.", want: [.init("picture meter")], kept: true),
    Said(text: "Try that new recipe, the one with the lemon and the chickpeas.", want: [.init("try recipe")], kept: true),
    Said(text: "Go through my closet and get rid of stuff I don't wear.", want: [.init("closet")], kept: true),
    Said(text: "Start looking for a new couch.", want: [.init("couch")], kept: true),
    Said(text: "Hang up the pictures in the hallway, finally.", want: [.init("hang pictures")], kept: true),
    Said(text: "Ask the vet why he's still limping.", want: [.init("ask vet limping")], kept: true),
    Said(text: "Tell Marcus thanks and that I'll pay him back.", want: [.init("tell marcus")], kept: true),
    Said(text: "Fix the gate. It's been stuck since the storm.", want: [.init("fix gate")], kept: true),
    Said(text: "Order more ink. We ran out.", want: [.init("order ink")], kept: true),
    Said(text: "Pay the parking ticket by Monday or it doubles.", want: [.init("parking ticket", "Mon 28")], kept: true),
    Said(text: "Bring the ladder back to Sam tomorrow, he needs it.", want: [.init("ladder sam", "Fri 25")], kept: true),
    Said(text: "Pick up the cake on Saturday and bring it to Maya's.", want: [.init("cake", "Sat 26")], kept: true),
    Said(text: "Vacuum the car and call my sister back.", want: [.init("vacuum car"), .init("call sister")], kept: true),
    Said(text: "Renew my library card. Oh, and buy stamps.", want: [.init("library card"), .init("stamps")], kept: true),
    Said(text: "Take out the recycling, wipe down the counters, and start the dishwasher.", want: [.init("recycling"), .init("counters"), .init("dishwasher")], kept: true),
    Said(text: "I need to email the school, and I have to get new tires.", want: [.init("email school"), .init("tires")], kept: true),
    Said(text: "Book the campsite, then tell everyone the dates.", want: [.init("campsite"), .init("tell dates")], kept: true),
]
