String backendUrl = "https://medverify-api.twerk.cc";
// String backendUrl="https://ab49-154-160-0-212.ngrok-free.app";

// Barcode scanning and pack photos as a way to *verify* are off for launch:
// we don't have barcode or image data for the register yet, and a scan that
// mostly returns "not found" reads as "this drug is fake". Turn back on once
// enough contributed barcodes have been approved — the scanner and photo code
// paths are still in place.
const bool photoAndBarcodeEnabled = false;

// Contributions: the "Scan Barcode" / "Add Photos" buttons on a result and
// the "Where did you buy this?" pharmacy prompt. Off for the first live
// version (decided 2026-12-06): photos contributed through the Data Handler
// had no moderation gate, so contributions come back in a later release once
// there is one. Turning this on also needs the privacy policy to list
// contributions again.
const bool contributionsEnabled = false;
