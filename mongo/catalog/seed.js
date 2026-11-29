// MongoDB room catalog (M2): one document per room, 5000 documents.
// Synthetic descriptive data. Price and room status stay in PostgreSQL.
db.room_catalog.drop();

const titles = { 1: "Single", 2: "Double", 3: "Twin", 4: "Family", 5: "Suite" };
const beds = {
  1: [{ kind: "single", count: 1 }],
  2: [{ kind: "queen", count: 1 }],
  3: [{ kind: "single", count: 2 }],
  4: [{ kind: "queen", count: 1 }, { kind: "single", count: 2 }],
  5: [{ kind: "king", count: 1 }]
};

const rooms = [];
for (let h = 1; h <= 20; h++) {
  const coastal = [0, 1, 3].includes((h - 1) % 5);   // Alger, Oran, Annaba
  for (let n = 1; n <= 250; n++) {
    const typeId = 1 + (n - 1) % 5;                  // same rule as PostgreSQL
    const doc = {
      _id: (h - 1) * 250 + n,                        // = room_id
      hotel_id: h,
      type_id: typeId,
      title: titles[typeId],
      amenities: ["wifi", "tv"],
      beds: beds[typeId]
    };

    if (n % 2 === 0) doc.amenities.push("air_conditioning");
    if (typeId >= 4 || n % 3 === 0) doc.amenities.push("minibar");

    // Optional fields: only some documents have them
    if (n % 4 === 0) doc.view = coastal ? "sea" : "garden";
    if (typeId === 4) doc.extras = { crib: { available: n % 2 === 0 } };
    if (typeId === 5 && n % 10 === 0) {
      doc.amenities.push("jacuzzi");
      doc.extras = { jacuzzi: { seats: 2 } };
    }
    rooms.push(doc);
  }
}

db.room_catalog.insertMany(rooms);
print("Documents in room_catalog: " + db.room_catalog.countDocuments());
