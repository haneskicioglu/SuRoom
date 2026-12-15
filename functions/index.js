const { onCall } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");

admin.initializeApp();

exports.testConnection = onCall((request) => {
    console.log("SuRoom connected to backend!");

    return {
        success: true,
        message: "SuRoom backend is working!"
    };
});