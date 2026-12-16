// Copyright (c) 2026 Vineet Bhatt
// The generator's fixed English word list, for W and WORDS (TEMPLATE_FORMAT.md, "Character classes").
// It holds at least 20 words of every length from 4 to 14, all lower-case a-z. It holds no word that is P under
// Appendix A, none of Appendix A's code words, none of bearer, basic, token and digest, which Q rejects, and no
// word that starts an example line or reads as a credential word. WordListTests checks all of this.
// ValuePinTests pins the whole list. Changing it changes the corpus, so it is a new corpus version.

enum WordList {
    static let words: [String] = [
        // 4 letters
        "bird", "boat", "cake", "door", "farm", "fish", "gold", "hill", "lake", "lamp", "leaf", "moon", "nest",
        "park", "rain", "rock", "rose", "sand", "ship", "star", "tree", "wave", "wind", "wolf", "yard",
        // 5 letters
        "apple", "brick", "chair", "cloud", "crane", "grass", "horse", "lemon", "mango", "ocean", "piano", "quilt",
        "river", "robin", "stone", "tiger", "train", "uncle", "vivid", "wheat", "yacht", "zebra",
        // 6 letters
        "anchor", "basket", "candle", "dragon", "empire", "forest", "garden", "hammer", "island", "jungle",
        "kettle", "ladder", "marble", "nickel", "orange", "pencil", "rabbit", "saddle", "tunnel", "velvet",
        "walnut", "yellow",
        // 7 letters
        "balcony", "cabinet", "cottage", "dolphin", "eclipse", "feather", "gallery", "harvest", "journey",
        "kingdom", "lantern", "mineral", "orchard", "pelican", "quarter", "rainbow", "sparrow", "theater",
        "village", "weather",
        // 8 letters
        "aircraft", "backpack", "calendar", "daylight", "elephant", "festival", "gardener", "hardware", "junction",
        "landmark", "mountain", "notebook", "painting", "question", "railroad", "sandwich", "teaspoon", "umbrella",
        "vacation", "windmill", "yearbook",
        // 9 letters
        "adventure", "butterfly", "chocolate", "dandelion", "education", "fireplace", "gardening", "happiness",
        "invention", "jellyfish", "landscape", "nightfall", "orchestra", "pineapple", "quicksand", "raspberry",
        "snowflake", "telephone", "vegetable", "waterfall", "xylophone",
        // 10 letters
        "atmosphere", "blackboard", "chandelier", "commitment", "dictionary", "earthquake", "friendship",
        "generation", "helicopter", "ingredient", "journalism", "lighthouse", "motorcycle", "newsletter",
        "playground", "restaurant", "strawberry", "technology", "understand", "volleyball", "watermelon",
        // 11 letters
        "achievement", "agriculture", "anniversary", "application", "arrangement", "cartography", "celebration",
        "combination", "competition", "cooperation", "demonstrate", "electricity", "environment", "grasshopper",
        "imagination", "legislation", "marshmallow", "observatory", "temperature", "wheelbarrow",
        // 12 letters
        "architecture", "championship", "construction", "conversation", "encyclopedia", "entrepreneur",
        "extinguisher", "headquarters", "independence", "intelligence", "kindergarten", "neighborhood",
        "presentation", "recreational", "refrigerator", "relationship", "rhododendron", "spokesperson",
        "thanksgiving", "thunderstorm", "transmission",
        // 13 letters
        "accommodation", "circumference", "communication", "concentration", "consciousness", "constellation",
        "determination", "entertainment", "environmental", "extraordinary", "international", "investigation",
        "kaleidoscopes", "manufacturers", "mediterranean", "neighbourhood", "questionnaire", "revolutionary",
        "understanding", "unforgettable",
        // 14 letters
        "accomplishment", "acknowledgment", "administration", "archaeological", "characteristic", "circumstantial",
        "congratulation", "discrimination", "encouragements", "implementation", "infrastructure", "interpretation",
        "irreconcilable", "mathematically", "photosynthesis", "recommendation", "representative", "responsibility",
        "transformation", "understandable"
    ]

    /// The words of exactly `length` letters, in list order.
    static func words(ofLength length: Int) -> [String] {
        words.filter { $0.unicodeScalars.count == length }
    }

    /// The short words that WORDS draws from: 4 to 7 letters.
    static let shortWords: [String] = words.filter { (4...7).contains($0.unicodeScalars.count) }
}
