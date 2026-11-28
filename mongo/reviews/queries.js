// MongoDB queries on hotel reviews (M1)

print("--- Q1: last 10 reviews of hotel 1 ---");
printjson(
  db.reviews.find(
    { hotel_id: 1 },
    { _id: 0, guest_id: 1, created_at: 1, "ratings.overall": 1, comment: 1 }
  )
  .sort({ created_at: -1, guest_id: 1 })
  .limit(10)
  .toArray()
);

print("--- Q2: poor cleanliness with no reply ---");
const poorNoReply = {
  "ratings.cleanliness": { $lte: 2 },
  reply: { $exists: false }
};
print("Count: " + db.reviews.countDocuments(poorNoReply));
printjson(
  db.reviews.find(
    poorNoReply,
    { _id: 0, hotel_id: 1, created_at: 1, "ratings.cleanliness": 1 }
  )
  .sort({ created_at: -1, hotel_id: 1 })
  .limit(5)
  .toArray()
);

print("--- Q3: average ratings per hotel (aggregation) ---");
printjson(
  db.reviews.aggregate([
    { $group: {
        _id: "$hotel_id",
        reviews: { $sum: 1 },
        avg_overall: { $avg: "$ratings.overall" },
        avg_cleanliness: { $avg: "$ratings.cleanliness" }
    } },
    { $project: {
        _id: 0,
        hotel_id: "$_id",
        reviews: 1,
        avg_overall: { $round: ["$avg_overall", 2] },
        avg_cleanliness: { $round: ["$avg_cleanliness", 2] }
    } },
    { $sort: { avg_overall: -1, hotel_id: 1 } }
  ]).toArray()
);

print("--- Q4: most frequent tags (aggregation) ---");
printjson(
  db.reviews.aggregate([
    { $unwind: "$tags" },
    { $group: { _id: "$tags", total: { $sum: 1 } } },
    { $sort: { total: -1, _id: 1 } }
  ]).toArray()
);
