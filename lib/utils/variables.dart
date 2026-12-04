String backendUrl = "https://medverify-api.twerk.cc";
// String backendUrl="https://ab49-154-160-0-212.ngrok-free.app";

// Barcode scanning and pack photos as a way to *verify* are off for launch:
// we don't have barcode or image data for the register yet, and a scan that
// mostly returns "not found" reads as "this drug is fake". Turn back on once
// enough contributed barcodes have been approved — the scanner and photo code
// paths are still in place.
const bool photoAndBarcodeEnabled = false;

// The "Scan Barcode" / "Add Photos" buttons on a result, which is how that
// data gets collected. Contributions wait for staff review before going live.
// On since the backend with the review queue was deployed
// (drugcheck_scraper, migrate/self-hosted). Against an older backend a
// contributed barcode would go live with no review, so don't point this build
// at one.
const bool contributionsEnabled = true;
