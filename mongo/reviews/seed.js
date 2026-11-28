// Synthetic hotel reviews (M1)
db.reviews.drop();

// Simple pseudo-random generator with a fixed seed:
// every run produces the same data
let seed = 42;
function randInt(min, max) {
  seed = (seed * 48271) % 2147483647;
  return min + (seed % (max - min + 1));
}

const TOTAL = 20000;
const BATCH = 1000;
const DAY = 24 * 60 * 60 * 1000;          // one day in milliseconds
const START = Date.UTC(2024, 0, 1);       // 2024-01-01

const TAGS = ["quiet", "family", "business", "noisy", "good_view", "central"];
const COMMENTS = {
  1: "Very bad stay",
  2: "Below expectations",
  3: "Average stay",
  4: "Good stay",
  5: "Excellent stay"
};

let batch = [];

for (let i = 0; i < TOTAL; i++) {
  const overall = randInt(1, 5);
  const createdAt = new Date(START + randInt(0, 999) * DAY);

  const doc = {
    hotel_id: randInt(1, 20),
    guest_id: randInt(1, 10000),
    type_id: randInt(1, 5),
    created_at: createdAt,
    ratings: {
      overall: overall,
      cleanliness: randInt(1, 5),
      service: randInt(1, 5)
    },
    comment: COMMENTS[overall],
    tags: []
  };

  // 0, 1 or 2 different tags
  const tagCount = randInt(0, 2);
  while (doc.tags.length < tagCount) {
    const tag = TAGS[randInt(0, TAGS.length - 1)];
    if (!doc.tags.includes(tag)) {
      doc.tags.push(tag);
    }
  }

  // Optional field: only about 30% of the reviews have a reply
  if (randInt(1, 10) <= 3) {
    doc.reply = {
      text: "Thank you for your feedback",
      replied_at: new Date(createdAt.getTime() + randInt(1, 7) * DAY)
    };
  }

  batch.push(doc);

  // Insert in batches of 1000
  if (batch.length === BATCH) {
    db.reviews.insertMany(batch);
    batch = [];
  }
}

if (batch.length > 0) {
  db.reviews.insertMany(batch);
}

print("Reviews inserted: " + db.reviews.countDocuments());
