import Foundation

/// Lists said out loud the way people talk, and what they meant. Made up. The `kept` ones were
/// written before a change and only looked at after it, so a better score there means it really
/// got better. Once looked at, they join the rest and new ones are written.
struct Said {
    struct Want {
        let words: [String]
        /// "Fri 25", "" for no day, "?" when people would disagree.
        let day: String
        init(_ words: String, _ day: String = "") { self.words = words.split(separator: " ").map(String.init); self.day = day }
    }
    let text: String
    let want: [Want]
    var never: [String] = []
    var kept = false
}

/// Thursday, December 24, 2026, 10 in the morning.
let cases: [Said] = [
    Said(text: "Call the bank, pick up the dry cleaning, and email Sam by Friday.", want: [.init("call bank", "?"), .init("dry cleaning", "?"), .init("email sam", "Fri 25")]),
    Said(text: "Okay so I need to call the bank tomorrow and then I gotta pick up the dry cleaning and um probably get groceries at some point this weekend.", want: [.init("call bank", "Fri 25"), .init("dry cleaning", "?"), .init("groceries", "Sat 26")]),
    Said(text: "I have to finish my paper by Sunday and I also need to do laundry and clean the kitchen.", want: [.init("paper", "Sun 27"), .init("laundry"), .init("kitchen")]),
    Said(text: "So tomorrow I need to get gas, drop off the package, and go to the store.", want: [.init("gas", "Fri 25"), .init("package", "Fri 25"), .init("store", "Fri 25")]),
    Said(text: "Remind me to call my mom because it's her birthday on Saturday.", want: [.init("call mom", "Sat 26")]),
    Said(text: "I need to buy eggs, milk and bread.", want: [.init("eggs milk bread")]),
    Said(text: "Let me think. I need to book the flights. Oh and also the hotel. And I should probably tell my boss I'm going to be out.", want: [.init("flights"), .init("hotel"), .init("boss")]),
    Said(text: "Pick up Maya at five and then take her to practice.", want: [.init("maya", "?"), .init("practice", "?")]),
    Said(text: "Call the dentist no wait call the doctor on Monday.", want: [.init("call doctor", "Mon 28")], never: ["dentist"]),
    Said(text: "I've got a lot going on this week. I need to submit the application by Wednesday, and I want to start packing.", want: [.init("application", "Wed 30"), .init("packing", "?")]),
    Said(text: "Um laundry dishes and take out the trash.", want: [.init("laundry"), .init("dishes"), .init("trash")]),
    Said(text: "Text Ana and Theo about dinner.", want: [.init("text ana theo dinner")]),
    Said(text: "I need to go to the grocery store and I also need to wrap presents and I don't know maybe go for a run.", want: [.init("grocery"), .init("wrap presents"), .init("run")]),
    Said(text: "Actually can you add get an oil change next week and renew my registration.", want: [.init("oil change", "Thu 31"), .init("registration", "?")]),
    Said(text: "Schedule a meeting with Jordan and send him the slides before Thursday.", want: [.init("meeting jordan", "?"), .init("slides", "?")]),
    Said(text: "I need to figure out what I'm doing for New Year's and get back to Chris about it.", want: [.init("new year's", "?"), .init("chris", "?")]),
    Said(text: "Just the car thing and the insurance thing.", want: [.init("car"), .init("insurance")]),
    Said(text: "Clean my room and put my clothes away and vacuum all by tonight.", want: [.init("room", "Thu 24"), .init("clothes", "Thu 24"), .init("vacuum", "Thu 24")]),
    Said(text: "Oh my gosh I forgot to pay rent. That needs to happen today. And then I need to mail the check.", want: [.init("pay rent", "Thu 24"), .init("mail check", "?")]),
    Said(text: "Study for the exam on Tuesday for like two hours and then review the slides.", want: [.init("study exam", "?"), .init("review slides", "?")]),

    Said(text: "I gotta renew my license, and oh shoot, I also have to return that package to Amazon by Monday.", want: [.init("license"), .init("package amazon", "Mon 28")]),
    Said(text: "Tomorrow morning call the landlord and in the afternoon pick up my suit.", want: [.init("landlord", "Fri 25"), .init("suit", "?")]),
    Said(text: "Get wrapping paper and tape from the store.", want: [.init("wrapping paper tape")]),
    Said(text: "So basically I just need to do the dishes.", want: [.init("dishes")]),
    Said(text: "Email the professor about the extension and print the forms, and then Saturday wash the car.", want: [.init("professor extension", "?"), .init("print forms", "?"), .init("wash car", "Sat 26")]),
    Said(text: "Nothing really, I'm just testing this out.", want: []),
    Said(text: "Book a haircut, actually never mind, don't book the haircut, just buy shampoo.", want: [.init("shampoo")], never: ["haircut"]),
    Said(text: "I have to write a thank you note to Grandma, call Uncle Ray back, and figure out what to wear on Sunday.", want: [.init("thank you note grandma", "?"), .init("call uncle ray", "?"), .init("wear", "?")]),
    Said(text: "Oh yeah and I need stamps, and I should call my brother this weekend.", want: [.init("stamps"), .init("call brother", "Sat 26")]),
    Said(text: "Ask Dana if she can watch the dog while we're gone next weekend.", want: [.init("dana dog", "?")]),

    Said(text: "Hey, so, I have that wedding next weekend, so I need to get my suit cleaned and buy a gift.", want: [.init("suit", "?"), .init("gift", "?")]),
    Said(text: "Text Marcus back.", want: [.init("text marcus")]),
    Said(text: "I need to fix the sink, call the plumber if I can't, and pay the water bill by the thirtieth.", want: [.init("sink", "?"), .init("plumber", "?"), .init("water bill", "?")]),
    Said(text: "Tonight finish the slides and charge my laptop, and tomorrow return the projector.", want: [.init("slides", "Thu 24"), .init("laptop", "Thu 24"), .init("projector", "Fri 25")]),
    Said(text: "Buy a birthday card for my aunt. Actually make that a thank you card.", want: [.init("card")], never: ["birthday"]),
    Said(text: "I've been so tired lately but I still need to go to the gym and meal prep.", want: [.init("gym"), .init("meal prep")]),
    Said(text: "Renew the passport and check if the dog needs shots before January.", want: [.init("passport", "?"), .init("dog shots", "?")]),
    Said(text: "Umm what else, oh, water the plants.", want: [.init("water plants")]),
    Said(text: "Get batteries, light bulbs and a new mop from Target on Saturday.", want: [.init("batteries light bulbs mop", "Sat 26")]),
    Said(text: "Cancel the gym membership and also the streaming thing, then email Priya the receipt on Monday.", want: [.init("gym membership"), .init("streaming"), .init("priya receipt", "Mon 28")]),
    Said(text: "Drop the kids at school, then swing by the bank, and don't let me forget the permission slip.", want: [.init("kids school", "?"), .init("bank"), .init("permission slip")]),
    Said(text: "I think I need to reschedule my physical, and also look into flights for spring break.", want: [.init("reschedule physical"), .init("flights spring break")]),
    Said(text: "Laundry tonight, groceries tomorrow, and the report is due Monday.", want: [.init("laundry", "Thu 24"), .init("groceries", "Fri 25"), .init("report", "Mon 28")]),
    Said(text: "Oh man, okay, the car needs an oil change and I gotta get the tires looked at too.", want: [.init("oil change"), .init("tires")]),
    Said(text: "On Monday I have to call the school and pick up the uniforms.", want: [.init("call school", "Mon 28"), .init("uniforms", "Mon 28")]),
    Said(text: "Can you remind me to take the chicken out of the freezer tonight?", want: [.init("chicken freezer", "Thu 24")]),
    Said(text: "Pay the electric bill, no wait, I did that already, pay the internet bill.", want: [.init("internet bill")], never: ["electric"]),
    Said(text: "I need paper towels, dish soap, and I should also vacuum the living room.", want: [.init("paper towels dish soap"), .init("vacuum living room")]),
    Said(text: "Finish my application essay by Sunday and ask my professor for a recommendation letter.", want: [.init("essay", "Sun 27"), .init("professor recommendation")]),
    Said(text: "Call grandma, she's been asking about me.", want: [.init("call grandma")]),
    // Dec 24, the next ten, written before voice went first in line and before the rules learned "I've been so
    // tired lately but I still need to…".
    Said(text: "Today was rough but I still have to email the landlord and take the recycling out.", want: [.init("landlord"), .init("recycling")], never: ["rough", "today"]),
    Said(text: "Uh let's see, renew my passport, get passport photos, and um, book the flights.", want: [.init("renew passport"), .init("passport photos"), .init("flights")]),
    Said(text: "I need to return that sweater before Saturday and I've gotta drop off a package at the post office.", want: [.init("return sweater", "Sat 26"), .init("package post office")]),
    Said(text: "Practice my presentation tonight and then print the handouts tomorrow morning.", want: [.init("presentation", "Thu 24"), .init("handouts", "Fri 25")]),
    Said(text: "We're out of dog food so I need to grab some, and the dog needs a vet appointment.", want: [.init("dog food"), .init("vet appointment")]),
    Said(text: "Text Jordan and Priya about dinner on Saturday.", want: [.init("jordan priya dinner", "?")]),
    Said(text: "Oil change Monday, actually scratch that, Tuesday, and pay the parking ticket.", want: [.init("oil change", "Tue 29"), .init("parking ticket")]),
    Said(text: "I keep forgetting to water the plants, and I should cancel that free trial before it charges me.", want: [.init("water plants"), .init("cancel free trial")]),
    Said(text: "Study for chemistry for two hours tomorrow and do the reading for history.", want: [.init("study chemistry", "Fri 25"), .init("reading history")]),
    Said(text: "Pick up my prescription.", want: [.init("pick prescription")]),

    // Dec 24, ten more, written after those rules and before anything was run on them.
    Said(text: "Hmm what do I need to do, I need to call my insurance company and I need to clean out the fridge.", want: [.init("insurance"), .init("clean fridge")], kept: true),
    Said(text: "Buy a birthday card for Sam by Friday, and wrap the gift.", want: [.init("birthday card sam", "Fri 25"), .init("wrap gift")], kept: true),
    Said(text: "My sister's flight lands at six so I gotta leave for the airport, and before that get gas.", want: [.init("airport", "?"), .init("gas")], kept: true),
    Said(text: "Sign the permission slip tonight, send in the rent, and don't let me forget the library books.", want: [.init("permission slip", "Thu 24"), .init("rent"), .init("library books")], kept: true),
    Said(text: "I really should go through my email, I've got like two hundred unread, and answer the one from the bank.", want: [.init("email"), .init("bank")], kept: true),
    Said(text: "Gym Monday Wednesday and Friday.", want: [.init("gym", "?")], kept: true),
    Said(text: "Work was a mess this morning but I need to finish the budget and send it to finance by Tuesday.", want: [.init("finish budget", "?"), .init("send finance", "Tue 29")], never: ["mess"], kept: true),
    Said(text: "Make a dentist appointment for the kids and one for me.", want: [.init("dentist kids")], kept: true),
    Said(text: "Trash goes out tomorrow. Also I need to defrost the turkey.", want: [.init("trash", "Fri 25"), .init("defrost turkey")], kept: true),
    Said(text: "Okay first laundry, then dishes, then I'm gonna work on the slides for an hour.", want: [.init("laundry"), .init("dishes"), .init("slides")], kept: true),
]

/// Words that are how somebody got there, not the thing to do.
let filler = ["okay", "ok", "um", "uh", "oh", "gotta", "probably", "actually", "basically", "i need to", "i have to", "i should", "i want to", "i also", "and i", "i don't know", "let me think", "can you", "just ", "so i"]

/// Right only if a person would leave the list alone: the right things, the right days, clean names.
func mistakes(_ got: [(name: String, day: String)], _ said: Said) -> [String] {
    var wrong: [String] = [], left = got
    for want in said.want {
        guard let i = left.firstIndex(where: { item in want.words.allSatisfy { item.name.lowercased().contains($0) } }) else {
            wrong.append("missing “\(want.words.joined(separator: " "))”"); continue
        }
        if want.day != "?", left[i].day != want.day { wrong.append("“\(left[i].name)” is \(left[i].day.isEmpty ? "no day" : left[i].day), not \(want.day.isEmpty ? "no day" : want.day)") }
        left.remove(at: i)
    }
    wrong += left.map { "extra “\($0.name)”" }
    for item in got {
        let name = item.name.lowercased() + " "
        if let word = filler.first(where: { name.hasPrefix($0 + ($0.hasSuffix(" ") ? "" : " ")) || name.contains(" " + $0 + " ") }) { wrong.append("“\(item.name)” has “\(word)” in it") }
        if let word = said.never.first(where: { name.contains($0) }) { wrong.append("kept “\(word)”") }
    }
    return wrong
}

func report(_ label: String, _ results: [(Said, [(name: String, day: String)])], seconds: [Double] = [], brief: Bool = false) {
    for (said, got) in brief ? [] : results {
        let wrong = mistakes(got, said)
        print(wrong.isEmpty ? "  ok" : " BAD", said.kept ? "(kept)" : "", said.text)
        print("       ", got.map { "[\($0.name)\($0.day.isEmpty ? "" : " · " + $0.day)]" }.joined(separator: " "))
        if !wrong.isEmpty { print("        ->", wrong.joined(separator: "; ")) }
    }
    func score(_ kept: Bool) -> String {
        let these = results.filter { $0.0.kept == kept }
        return "\(these.filter { mistakes($0.1, $0.0).isEmpty }.count) of \(these.count)"
    }
    print("\(label): \(score(false)) right, and \(score(true)) of the ones kept aside")
    if !seconds.isEmpty { print("  time: \(seconds.sorted()[seconds.count / 2].formatted(.number.precision(.fractionLength(1)))) s usually, \(seconds.max()!.formatted(.number.precision(.fractionLength(1)))) s at most") }
}
