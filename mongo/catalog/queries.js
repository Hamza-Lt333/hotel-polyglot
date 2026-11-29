// Queries on the room catalog (M2)

// Q1: rooms of hotel 1 that have BOTH wifi and jacuzzi
const q1 = { hotel_id: 1, amenities: { $all: ["wifi", "jacuzzi"] } };
print("Q1: matching rooms = " + db.room_catalog.countDocuments(q1));
printjson(db.room_catalog.find(q1).sort({ _id: 1 }).limit(3).toArray());

// Q2: rooms of hotel 1 with at least 2 single beds.
// $elemMatch: both conditions must be true for the SAME array element.
const q2 = {
  hotel_id: 1,
  beds: { $elemMatch: { kind: "single", count: { $gte: 2 } } }
};
print("Q2: matching rooms = " + db.room_catalog.countDocuments(q2));
printjson(db.room_catalog.find(q2, { title: 1, beds: 1 })
  .sort({ _id: 1 }).limit(3).toArray());

// Q3: the 3 most common amenities of each hotel
print("Q3: top amenities per hotel");
printjson(db.room_catalog.aggregate([
  { $unwind: "$amenities" },                   // one document per amenity
  { $group: { _id: { hotel_id: "$hotel_id", amenity: "$amenities" },
              rooms: { $sum: 1 } } },
  { $sort: { "_id.hotel_id": 1, rooms: -1, "_id.amenity": 1 } },
  { $group: { _id: "$_id.hotel_id",
              amenities: { $push: { name: "$_id.amenity", rooms: "$rooms" } } } },
  { $project: { top3: { $slice: ["$amenities", 3] } } },
  { $sort: { _id: 1 } }
]).toArray());
