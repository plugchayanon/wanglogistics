const {onRequest, onCall} = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const axios = require("axios");

// Initialize Firebase Admin
admin.initializeApp();

/**
 * Utility function to generate dataKey for current date
 * @return {string} Date string in YYYY-MM-DD format
 */
function getCurrentDataKey() {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).
      padStart(2, "0")}-${String(now.getDate()).padStart(2, "0")}`;
}

/**
 * Cloud Function to sync route data from external API to Firestore
 * This function can be called from the Flutter app to sync route data
 */
exports.syncRouteData = onCall({
  region: "asia-southeast1",
}, async (request) => {
  try {
    // Get authentication context
    const {auth} = request;
    if (!auth) {
      throw new Error("Authentication required");
    }

    console.log(`Route sync initiated by user: ${auth.uid}`);

    // API configuration
    const API_BASE_URL = "https://your-api-endpoint.com"; // Replace with actual API
    const API_TIMEOUT = 30000; // 30 seconds

    // Fetch route data from external API
    console.log("Fetching route data from API...");
    const response = await axios.get(`${API_BASE_URL}/routes`, {
      timeout: API_TIMEOUT,
      headers: {
        "Content-Type": "application/json",
        // Add any required API keys or authentication headers here
        // "Authorization": "Bearer YOUR_API_KEY",
      },
    });

    if (!response.data || !Array.isArray(response.data)) {
      throw new Error("Invalid API response format");
    }

    const routesFromAPI = response.data;
    console.log(`Fetched ${routesFromAPI.length} routes from API`);

    // Get Firestore reference
    const db = admin.firestore();
    const routesDoc = db.collection("Logistics").doc("routes");

    // Process and transform route data
    const processedRoutes = [];

    for (const apiRoute of routesFromAPI) {
      // Validate required fields
      if (!apiRoute.ms_code || !apiRoute.ms_name) {
        console.warn(`Skipping invalid route: ${JSON.stringify(apiRoute)}`);
        continue;
      }

      // Transform API data to match our Route model
      const routeData = {
        ms_code: apiRoute.ms_code,
        ms_name: apiRoute.ms_name,
        created_at: admin.firestore.Timestamp.now(),
        updated_at: admin.firestore.Timestamp.now(),
      };

      processedRoutes.push(routeData);
    }

    // Update document with routes array and sync metadata
    const updateData = {
      routes: processedRoutes,
      last_sync: admin.firestore.Timestamp.now(),
      total_routes: processedRoutes.length,
      sync_by: auth.uid,
      api_response_count: routesFromAPI.length,
    };

    await routesDoc.set(updateData, {merge: true});

    console.log(`Successfully synced ${processedRoutes.length} routes`);

    return {
      success: true,
      message: `Successfully synced ${processedRoutes.length} routes`,
      data: {
        total_routes: processedRoutes.length,
        sync_timestamp: new Date().toISOString(),
        routes: processedRoutes.map((route) => ({
          ms_code: route.ms_code,
          ms_name: route.ms_name,
        })),
      },
    };
  } catch (error) {
    console.error("Route sync error:", error);

    // Return error response
    throw new Error(`Sync failed: ${error.message}`);
  }
});

/**
 * HTTP endpoint for manual sync (for testing)
 */
exports.syncRouteDataHTTP = onRequest({
  region: "asia-southeast1",
  cors: true,
}, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({error: "Method not allowed"});
      return;
    }

    // For HTTP endpoint, we'll skip auth for testing
    // In production, implement proper authentication

    console.log("HTTP Route sync initiated");

    // Mock API data for testing (since we don't have real API yet)
    const mockRoutes = [
      {ms_code: "R001", ms_name: "กรุงเทพ - ชลบุรี"},
      {ms_code: "R002", ms_name: "กรุงเทพ - พัทยา"},
      {ms_code: "R003", ms_name: "กรุงเทพ - ระยong"},
      {ms_code: "R004", ms_name: "ชลบุรี - พัทยา"},
      {ms_code: "R005", ms_name: "กรุงเทพ - สระแก้ว"},
    ];

    console.log(`Processing ${mockRoutes.length} mock routes`);

    // Get Firestore reference
    const db = admin.firestore();
    const routesDoc = db.collection("Logistics").doc("routes");

    // Process routes
    const processedRoutes = [];

    for (const apiRoute of mockRoutes) {
      const routeData = {
        ms_code: apiRoute.ms_code,
        ms_name: apiRoute.ms_name,
        created_at: admin.firestore.Timestamp.now(),
        updated_at: admin.firestore.Timestamp.now(),
      };

      processedRoutes.push(routeData);
    }

    // Update document with routes array and sync metadata
    const updateData = {
      routes: processedRoutes,
      last_sync: admin.firestore.Timestamp.now(),
      total_routes: processedRoutes.length,
      sync_by: "manual_http",
      api_response_count: mockRoutes.length,
    };

    // Save to Firestore
    await routesDoc.set(updateData, {merge: true});

    console.log(
        `Successfully synced ${processedRoutes.length} routes via HTTP`,
    );

    res.json({
      success: true,
      message: `Successfully synced ${processedRoutes.length} routes`,
      data: {
        total_routes: processedRoutes.length,
        sync_timestamp: new Date().toISOString(),
        routes: processedRoutes.map((route) => ({
          ms_code: route.ms_code,
          ms_name: route.ms_name,
        })),
      },
    });
  } catch (error) {
    console.error("HTTP Route sync error:", error);
    res.status(500).json({
      error: "Sync failed",
      message: error.message,
    });
  }
});

/**
 * Function to get route sync status
 */
exports.getRouteSyncStatus = onCall({
  region: "asia-southeast1",
}, async (request) => {
  try {
    const {auth} = request;
    if (!auth) {
      throw new Error("Authentication required");
    }

    const db = admin.firestore();
    const routeDoc = await db.collection("Logistics").doc("routes").get();

    if (!routeDoc.exists) {
      return {
        success: true,
        data: {
          total_routes: 0,
          last_sync: null,
          sync_by: null,
        },
      };
    }

    const data = routeDoc.data();
    return {
      success: true,
      data: {
        total_routes: data.total_routes || 0,
        last_sync: data.last_sync,
        sync_by: data.sync_by,
        api_response_count: data.api_response_count,
      },
    };
  } catch (error) {
    console.error("Get sync status error:", error);
    throw new Error(`Failed to get sync status: ${error.message}`);
  }
});

/**
 * Cloud Function to sync pickup data from Wang Pharma API to Firestore
 * This function syncs pickup data for a specific route, handling both goods (invoice=0) and invoices (invoice=1)
 */
exports.syncPickupData = onCall({
  region: "asia-southeast1",
}, async (request) => {
  try {
    // Get authentication context
    const {auth, data} = request;
    if (!auth) {
      throw new Error("Authentication required");
    }

    const {routeCode} = data;
    if (!routeCode) {
      throw new Error("Route code is required");
    }

    console.log(
        `Pickup sync initiated for route: ${routeCode} by user: ${auth.uid}`,
    );

    // Wang Pharma API configuration
    const API_BASE_URL = "https://www.wangpharma.com/API/1061/pickup.php";
    const API_TIMEOUT = 30000; // 30 seconds

    // Fetch both goods (invoice=0) and invoices (invoice=1) data
    console.log(`Fetching goods data (invoice=0) for route ${routeCode} from API...`);
    const goodsResponse = await axios.get(API_BASE_URL, {
      timeout: API_TIMEOUT,
      params: {
        route: routeCode,
        invoice: 0,
      },
      headers: {
        "Content-Type": "application/json",
        "User-Agent": "Logistics-App/1.0",
      },
    });

    console.log(`Fetching invoices data (invoice=1) for route ${routeCode} from API...`);
    const invoicesResponse = await axios.get(API_BASE_URL, {
      timeout: API_TIMEOUT,
      params: {
        route: routeCode,
        invoice: 1,
      },
      headers: {
        "Content-Type": "application/json",
        "User-Agent": "Logistics-App/1.0",
      },
    });

    // Process goods data (invoice=0)
    let goodsFromAPI = [];
    if (goodsResponse.data) {
      if (Array.isArray(goodsResponse.data)) {
        goodsFromAPI = goodsResponse.data;
      } else if (goodsResponse.data.data && Array.isArray(goodsResponse.data.data)) {
        goodsFromAPI = goodsResponse.data.data;
      } else if (typeof goodsResponse.data === "object") {
        goodsFromAPI = [goodsResponse.data];
      }
    }

    // Process invoices data (invoice=1)
    let invoicesFromAPI = [];
    if (invoicesResponse.data) {
      if (Array.isArray(invoicesResponse.data)) {
        invoicesFromAPI = invoicesResponse.data;
      } else if (invoicesResponse.data.data && Array.isArray(invoicesResponse.data.data)) {
        invoicesFromAPI = invoicesResponse.data.data;
      } else if (typeof invoicesResponse.data === "object") {
        invoicesFromAPI = [invoicesResponse.data];
      }
    }

    console.log(
        `Fetched ${goodsFromAPI.length} goods and ${invoicesFromAPI.length} invoices from API ` +
        `for route ${routeCode}`,
    );

    // Helper function to group API data by mem_code
    const groupApiData = (apiData, dataType) => {
      console.log(`📊 Grouping ${dataType} API data by mem_code to merge shipments...`);
      const groupedData = new Map();

      for (const apiRecord of apiData) {
        const memCode = (apiRecord.mem_code &&
          apiRecord.mem_code.toString()) || "";
        const shipmentNo = (apiRecord.Shipment_No &&
          apiRecord.Shipment_No.toString()) || "";

        if (!memCode) {
          console.warn(`⚠️ Skipping ${dataType} record without mem_code`);
          continue;
        }

        console.log(`🔍 Processing ${dataType}: ${memCode} shipment: "${shipmentNo}"`);

        if (groupedData.has(memCode)) {
          // Customer already exists, append shipment number
          const existingRecord = groupedData.get(memCode);
          const existingShipmentNo = (existingRecord.Shipment_No &&
            existingRecord.Shipment_No.toString()) || "";

          if (existingShipmentNo && shipmentNo &&
              !existingShipmentNo.includes(shipmentNo)) {
            existingRecord.Shipment_No = existingShipmentNo + "," + shipmentNo;
            console.log(`📦 Merged ${dataType}: ${memCode} shipments: "${existingRecord.Shipment_No}"`);
          }

          // Update fields with latest values (preserve merged Shipment_No)
          const mergedShipmentNo = existingRecord.Shipment_No;
          Object.assign(existingRecord, apiRecord);
          existingRecord.Shipment_No = mergedShipmentNo;
        } else {
          // New customer
          groupedData.set(memCode, {...apiRecord});
          console.log(`🆕 New ${dataType}: ${memCode} shipment: "${shipmentNo}"`);
        }
      }

      console.log(`📊 Grouped ${apiData.length} ${dataType} records ` +
        `into ${groupedData.size} customers`);
      return groupedData;
    };

    // Group both goods and invoices data
    const groupedGoodsData = groupApiData(goodsFromAPI, "goods");
    const groupedInvoicesData = groupApiData(invoicesFromAPI, "invoices");

    // Get current date for datakey
    const dataKey = getCurrentDataKey();

    console.log(`📅 Using dataKey: ${dataKey} for route: ${routeCode}`);

    // Get Firestore references with new structure
    const db = admin.firestore();
    
    // Separate collections for goods and invoices
    const goodsCollectionRef = db.collection("Logistics")
        .doc("pickup")
        .collection(dataKey)
        .doc("goods")
        .collection(routeCode);
        
    const invoicesCollectionRef = db.collection("Logistics")
        .doc("pickup")
        .collection(dataKey)
        .doc("invoices")
        .collection(routeCode);

    // Helper function to get existing data
    const getExistingData = async (collectionRef) => {
      const existingDocs = await collectionRef.get();
      const existingMap = new Map();
      existingDocs.forEach((doc) => {
        const data = doc.data();
        if (data.mem_code) {
          existingMap.set(data.mem_code, data);
        }
      });
      return existingMap;
    };

    // Get existing data for both goods and invoices
    const existingGoodsMap = await getExistingData(goodsCollectionRef);
    const existingInvoicesMap = await getExistingData(invoicesCollectionRef);

    // Process and transform pickup data
    const batch = db.batch();
    const goodsStats = {new: 0, updated: 0, unchanged: 0};
    const invoicesStats = {new: 0, updated: 0, unchanged: 0};

    // Helper function to process pickup data
    const processPickupData = async (groupedData, existingMap, collectionRef, dataType, stats) => {
      for (const [memCode, apiPickup] of groupedData) {
        console.log(`🔍 Processing ${dataType} grouped data for: ${memCode}`);
        console.log(`   Final Shipment_No: "${apiPickup.Shipment_No}"`);

        // Validate required fields
        if (!apiPickup.mem_code) {
          console.warn(
              `Skipping ${dataType} without mem_code: ${JSON.stringify(apiPickup)}`,
          );
          continue;
        }

        // Transform API data to match our Pickup model
        const pickupData = {
          mem_no: apiPickup.mem_no || "",
          Shipment_No: apiPickup.Shipment_No || "",
          mem_img: apiPickup.mem_img || "",
          mem_code: apiPickup.mem_code || "",
          mem_name: apiPickup.mem_name || "",
          mem_route: apiPickup.mem_route || "",
          mem_daystart: apiPickup.mem_daystart || "",
          mem_dayend: apiPickup.mem_dayend || "",
          mem_time: apiPickup.mem_time || "",
          mem_address: apiPickup.mem_address || "",
          mem_address1: apiPickup.mem_address1 || "",
          mem_address2: apiPickup.mem_address2 || "",
          lg_set: apiPickup.lg_set || "",
          lg_box: apiPickup.lg_box || "",
          lg_stdate: apiPickup.lg_stdate || "",
          lg_sttime: apiPickup.lg_sttime || "",
          mem_sale: apiPickup.mem_sale || "",
          mem_qc: apiPickup.mem_qc || "",
          mem_pack: apiPickup.mem_pack || "",
          mem_logistic: apiPickup.mem_logistic || "",
          last_Dship: apiPickup.last_Dship || "",
          last_Tship: apiPickup.last_Tship || "",
          mem_phoneshop: apiPickup.mem_phoneshop || "",
          mem_owner: apiPickup.mem_owner || "",
          mem_ownermobile: apiPickup.mem_ownermobile || "",
          mem_pharma: apiPickup.mem_pharma || "",
          mem_pharmamobile: apiPickup.mem_pharmamobile || "",
          invoice: parseInt(apiPickup.invoice) || 0,
          dataType: dataType, // Add data type for reference
          createdAt: admin.firestore.Timestamp.now(),
          updatedAt: admin.firestore.Timestamp.now(),
        };

        // Check if this is a new or updated pickup
        const existingPickup = existingMap.get(apiPickup.mem_code);

        if (!existingPickup) {
          // New pickup - but check if document exists due to batch processing
          pickupData.createdAt = admin.firestore.Timestamp.now();
          const docRef = collectionRef.doc(apiPickup.mem_code);

          // Check if document was already created in this batch
          const checkDoc = await docRef.get();
          if (checkDoc.exists) {
            // Document exists but not in our initial scan (race condition)
            const existingData = checkDoc.data();
            const existingShipmentNo = existingData.Shipment_No || "";
            const newShipmentNo = pickupData.Shipment_No || "";

            if (existingShipmentNo && newShipmentNo &&
                !existingShipmentNo.includes(newShipmentNo)) {
              pickupData.Shipment_No = existingShipmentNo + "," + newShipmentNo;
            } else if (existingShipmentNo && !newShipmentNo) {
              pickupData.Shipment_No = existingShipmentNo;
            }

            pickupData.updatedAt = admin.firestore.Timestamp.now();
            pickupData.createdAt = existingData.createdAt;
            batch.set(docRef, pickupData, {merge: true});
            stats.updated++;
            console.log(`🔄 Updated existing ${dataType} (race condition): ${memCode}`);
          } else {
            batch.set(docRef, pickupData);
            stats.new++;
            console.log(`🆕 Added new ${dataType}: ${memCode}`);
          }
        } else {
          // Check if data has changed
          const hasChanged = [
            "mem_no", "mem_img", "mem_name", "mem_route", "mem_daystart",
            "mem_dayend", "mem_time", "mem_address", "mem_address1",
            "mem_address2", "lg_set", "lg_box", "lg_stdate", "lg_sttime",
            "mem_sale", "mem_qc", "mem_pack", "mem_logistic", "last_Dship",
            "last_Tship", "mem_phoneshop", "mem_owner", "mem_ownermobile",
            "mem_pharma", "mem_pharmamobile", "invoice",
          ].some((field) => {
            const existingValue = (existingPickup[field] || "").toString();
            const newValue = (pickupData[field] || "").toString();
            return existingValue !== newValue;
          });

          // Handle Shipment_No separately (append logic)
          const existingShipmentNo = (existingPickup.Shipment_No || "").toString();
          const newShipmentNo = (pickupData.Shipment_No || "").toString();
          let shipmentChanged = false;

          if (existingShipmentNo && newShipmentNo &&
              !existingShipmentNo.includes(newShipmentNo)) {
            pickupData.Shipment_No = existingShipmentNo + "," + newShipmentNo;
            shipmentChanged = true;
            console.log(
                `📦 Appending ${dataType} shipment for ${memCode}: ` +
                `"${existingShipmentNo}" + "${newShipmentNo}" = ` +
                `"${pickupData.Shipment_No}"`,
            );
          } else if (existingShipmentNo && !newShipmentNo) {
            pickupData.Shipment_No = existingShipmentNo;
          }

          if (hasChanged || shipmentChanged) {
            pickupData.updatedAt = admin.firestore.Timestamp.now();
            pickupData.createdAt = existingPickup.createdAt ||
                admin.firestore.Timestamp.now();

            const docRef = collectionRef.doc(apiPickup.mem_code);
            batch.set(docRef, pickupData, {merge: true});
            stats.updated++;
            console.log(`🔄 Updated ${dataType}: ${memCode}`);
          } else {
            stats.unchanged++;
            console.log(`➖ Unchanged ${dataType}: ${memCode}`);
          }
        }
      }
    };

    // Process both goods and invoices data
    await processPickupData(groupedGoodsData, existingGoodsMap, goodsCollectionRef, "goods", goodsStats);
    await processPickupData(groupedInvoicesData, existingInvoicesMap, invoicesCollectionRef, "invoices", invoicesStats);

    // Commit batch updates
    await batch.commit();

    // Verify the actual data in Firestore after commit
    console.log("🔍 Verifying goods data in Firestore after batch commit:");
    for (const apiPickup of goodsFromAPI.slice(0, 2)) {
      if (apiPickup.mem_code) {
        const verifyDoc = await goodsCollectionRef.doc(apiPickup.mem_code).get();
        if (verifyDoc.exists) {
          const verifyData = verifyDoc.data();
          console.log(`✅ Verified goods: ${apiPickup.mem_code} - Shipment_No: "${verifyData.Shipment_No}"`);
        }
      }
    }

    console.log("🔍 Verifying invoices data in Firestore after batch commit:");
    for (const apiPickup of invoicesFromAPI.slice(0, 2)) {
      if (apiPickup.mem_code) {
        const verifyDoc = await invoicesCollectionRef.doc(apiPickup.mem_code).get();
        if (verifyDoc.exists) {
          const verifyData = verifyDoc.data();
          console.log(`✅ Verified invoices: ${apiPickup.mem_code} - Shipment_No: "${verifyData.Shipment_No}"`);
        }
      }
    }

    // Update route sync metadata with new structure for both goods and invoices
    const goodsMetadataRef = db.collection("Logistics")
        .doc("pickup")
        .collection(dataKey)
        .doc("goods")
        .collection(routeCode)
        .doc("_metadata");

    const invoicesMetadataRef = db.collection("Logistics")
        .doc("pickup")
        .collection(dataKey)
        .doc("invoices")
        .collection(routeCode)
        .doc("_metadata");

    // Save goods metadata
    await goodsMetadataRef.set({
      route_code: routeCode,
      data_key: dataKey,
      data_type: "goods",
      invoice_type: 0,
      last_sync: admin.firestore.Timestamp.now(),
      total_pickups: goodsFromAPI.length,
      new_pickups: goodsStats.new,
      updated_pickups: goodsStats.updated,
      unchanged_pickups: goodsStats.unchanged,
      sync_by: auth.uid,
      api_response_count: goodsFromAPI.length,
    }, {merge: true});

    // Save invoices metadata
    await invoicesMetadataRef.set({
      route_code: routeCode,
      data_key: dataKey,
      data_type: "invoices",
      invoice_type: 1,
      last_sync: admin.firestore.Timestamp.now(),
      total_pickups: invoicesFromAPI.length,
      new_pickups: invoicesStats.new,
      updated_pickups: invoicesStats.updated,
      unchanged_pickups: invoicesStats.unchanged,
      sync_by: auth.uid,
      api_response_count: invoicesFromAPI.length,
    }, {merge: true});

    const totalStats = {
      new: goodsStats.new + invoicesStats.new,
      updated: goodsStats.updated + invoicesStats.updated,
      unchanged: goodsStats.unchanged + invoicesStats.unchanged,
    };

    const resultMessage = `Route ${routeCode}: Goods (${goodsStats.new} new, ${goodsStats.updated} updated, ${goodsStats.unchanged} unchanged), ` +
        `Invoices (${invoicesStats.new} new, ${invoicesStats.updated} updated, ${invoicesStats.unchanged} unchanged)`;
    console.log(`Pickup sync completed - ${resultMessage}`);

    return {
      success: true,
      message: resultMessage,
      data: {
        route_code: routeCode,
        goods: {
          total_pickups: goodsFromAPI.length,
          new_pickups: goodsStats.new,
          updated_pickups: goodsStats.updated,
          unchanged_pickups: goodsStats.unchanged,
        },
        invoices: {
          total_pickups: invoicesFromAPI.length,
          new_pickups: invoicesStats.new,
          updated_pickups: invoicesStats.updated,
          unchanged_pickups: invoicesStats.unchanged,
        },
        total: {
          new_pickups: totalStats.new,
          updated_pickups: totalStats.updated,
          unchanged_pickups: totalStats.unchanged,
        },
        sync_timestamp: new Date().toISOString(),
      },
    };
  } catch (error) {
    console.error("Pickup sync error:", error);
    throw new Error(`Pickup sync failed: ${error.message}`);
  }
});

/**
 * Cloud Function to sync pickup data for all routes
 */
exports.syncAllPickupData = onCall({
  region: "asia-southeast1",
}, async (request) => {
  try {
    const {auth} = request;
    if (!auth) {
      throw new Error("Authentication required");
    }

    console.log(`Batch pickup sync initiated by user: ${auth.uid}`);

    // Get all available routes
    const db = admin.firestore();
    const routesDoc = await db.collection("Logistics").doc("routes").get();

    if (!routesDoc.exists) {
      throw new Error("No routes found. Please sync routes first.");
    }

    const routesData = routesDoc.data();
    const routes = routesData.routes || [];

    if (routes.length === 0) {
      throw new Error("No routes available for sync");
    }

    console.log(`Starting batch sync for ${routes.length} routes`);

    const syncResults = [];
    let totalGoodsNew = 0;
    let totalGoodsUpdated = 0;
    let totalGoodsUnchanged = 0;
    let totalInvoicesNew = 0;
    let totalInvoicesUpdated = 0;
    let totalInvoicesUnchanged = 0;
    const failedRoutes = [];

    // Sync each route sequentially to avoid overwhelming the API
    for (const route of routes) {
      try {
        console.log(`Syncing route: ${route.ms_code}`);

        // Call the pickup sync function for this route
        const routeResult = await exports.syncPickupData.handler({
          auth: auth,
          data: {routeCode: route.ms_code},
        });

        if (routeResult.success) {
          syncResults.push(routeResult.data);
          totalGoodsNew += (routeResult.data.goods && routeResult.data.goods.new_pickups) || 0;
          totalGoodsUpdated += (routeResult.data.goods && routeResult.data.goods.updated_pickups) || 0;
          totalGoodsUnchanged += (routeResult.data.goods && routeResult.data.goods.unchanged_pickups) || 0;
          totalInvoicesNew += (routeResult.data.invoices && routeResult.data.invoices.new_pickups) || 0;
          totalInvoicesUpdated += (routeResult.data.invoices && routeResult.data.invoices.updated_pickups) || 0;
          totalInvoicesUnchanged += (routeResult.data.invoices && routeResult.data.invoices.unchanged_pickups) || 0;
        }

        // Add delay between requests to be respectful to the API
        await new Promise((resolve) => setTimeout(resolve, 1000));
      } catch (error) {
        console.error(`Failed to sync route ${route.ms_code}:`, error);
        failedRoutes.push({
          route_code: route.ms_code,
          error: error.message,
        });
      }
    }

    // Calculate totals
    const totalNew = totalGoodsNew + totalInvoicesNew;
    const totalUpdated = totalGoodsUpdated + totalInvoicesUpdated;
    const totalUnchanged = totalGoodsUnchanged + totalInvoicesUnchanged;

    // Update batch sync metadata
    const batchSyncRef = db.collection("Logistics").doc("pickup_batch_sync");
    await batchSyncRef.set({
      last_sync: admin.firestore.Timestamp.now(),
      sync_by: auth.uid,
      total_routes_attempted: routes.length,
      successful_routes: syncResults.length,
      failed_routes: failedRoutes.length,
      goods: {
        total_new_pickups: totalGoodsNew,
        total_updated_pickups: totalGoodsUpdated,
        total_unchanged_pickups: totalGoodsUnchanged,
      },
      invoices: {
        total_new_pickups: totalInvoicesNew,
        total_updated_pickups: totalInvoicesUpdated,
        total_unchanged_pickups: totalInvoicesUnchanged,
      },
      total: {
        total_new_pickups: totalNew,
        total_updated_pickups: totalUpdated,
        total_unchanged_pickups: totalUnchanged,
      },
      failed_route_details: failedRoutes,
      sync_results: syncResults,
    }, {merge: true});

    const resultMessage = `Batch sync completed: ` +
        `${syncResults.length}/${routes.length} routes successful. ` +
        `Goods: ${totalGoodsNew} new, ${totalGoodsUpdated} updated, ${totalGoodsUnchanged} unchanged. ` +
        `Invoices: ${totalInvoicesNew} new, ${totalInvoicesUpdated} updated, ${totalInvoicesUnchanged} unchanged`;
    console.log(resultMessage);

    return {
      success: true,
      message: resultMessage,
      data: {
        total_routes: routes.length,
        successful_routes: syncResults.length,
        failed_routes_count: failedRoutes.length,
        goods: {
          total_new_pickups: totalGoodsNew,
          total_updated_pickups: totalGoodsUpdated,
          total_unchanged_pickups: totalGoodsUnchanged,
        },
        invoices: {
          total_new_pickups: totalInvoicesNew,
          total_updated_pickups: totalInvoicesUpdated,
          total_unchanged_pickups: totalInvoicesUnchanged,
        },
        total: {
          total_new_pickups: totalNew,
          total_updated_pickups: totalUpdated,
          total_unchanged_pickups: totalUnchanged,
        },
        sync_timestamp: new Date().toISOString(),
        route_results: syncResults,
        failed_routes: failedRoutes,
      },
    };
  } catch (error) {
    console.error("Batch pickup sync error:", error);
    throw new Error(`Batch pickup sync failed: ${error.message}`);
  }
});

/**
 * HTTP endpoint for pickup sync (for testing)
 */
exports.syncPickupDataHTTP = onRequest({
  region: "asia-southeast1",
  cors: true,
}, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({error: "Method not allowed"});
      return;
    }

    const {route, invoice} = req.body;
    if (!route) {
      res.status(400).json({error: "Route parameter is required"});
      return;
    }

    const invoiceType = parseInt(invoice) || 0; // Default to goods (0)
    const dataType = invoiceType === 0 ? "goods" : "invoices";

    console.log(`HTTP Pickup sync initiated for route: ${route}, invoice type: ${invoiceType} (${dataType})`);

    // Get current date for datakey
    const dataKey = getCurrentDataKey();

    // Mock pickup data for testing based on invoice type
    const mockPickups = [
      {
        mem_code: `CUST001_${route}`,
        mem_name: "บริษัท เทสต์ จำกัด",
        mem_name_e: "Test Company Limited",
        mem_add: "123 ถนนเทสต์",
        mem_tel: "02-123-4567",
        lg_set: 2,
        lg_box: 5,
        invoice: invoiceType,
        dataType: dataType,
      },
      {
        mem_code: `CUST002_${route}`,
        mem_name: "ร้านยาเทสต์",
        mem_name_e: "Test Pharmacy",
        mem_add: "456 ถนนตัวอย่าง",
        mem_tel: "02-987-6543",
        lg_set: 1,
        lg_box: 3,
        invoice: invoiceType,
        dataType: dataType,
      },
    ];

    const db = admin.firestore();
    const routeCollectionRef = db.collection("Logistics")
        .doc("pickup")
        .collection(dataKey)
        .doc(dataType)
        .collection(route);

    // Process mock data
    const batch = db.batch();

    for (const pickup of mockPickups) {
      const pickupData = {
        ...pickup,
        created_at: admin.firestore.Timestamp.now(),
        updated_at: admin.firestore.Timestamp.now(),
      };

      const docRef = routeCollectionRef.doc(pickup.mem_code);
      batch.set(docRef, pickupData);
    }

    await batch.commit();

    res.json({
      success: true,
      message: `Successfully synced ${mockPickups.length} mock ${dataType} ` +
          `for route ${route}`,
      data: {
        route_code: route,
        data_type: dataType,
        invoice_type: invoiceType,
        total_pickups: mockPickups.length,
        sync_timestamp: new Date().toISOString(),
      },
    });
  } catch (error) {
    console.error("HTTP Pickup sync error:", error);
    res.status(500).json({
      error: "Pickup sync failed",
      message: error.message,
    });
  }
});

/**
 * Function to get pickup sync status for a route
 */
exports.getPickupSyncStatus = onCall({
  region: "asia-southeast1",
}, async (request) => {
  try {
    const {auth, data} = request;
    if (!auth) {
      throw new Error("Authentication required");
    }

    const {routeCode, dataKey} = data;
    if (!routeCode) {
      throw new Error("Route code is required");
    }

    // Use current date if no dataKey provided
    const currentDataKey = dataKey || getCurrentDataKey();

    const db = admin.firestore();
    
    // Get metadata for both goods and invoices
    const goodsMetadataDoc = await db.collection("Logistics")
        .doc("pickup")
        .collection(currentDataKey)
        .doc("goods")
        .collection(routeCode)
        .doc("_metadata")
        .get();

    const invoicesMetadataDoc = await db.collection("Logistics")
        .doc("pickup")
        .collection(currentDataKey)
        .doc("invoices")
        .collection(routeCode)
        .doc("_metadata")
        .get();

    // Prepare response data
    const responseData = {
      route_code: routeCode,
      data_key: currentDataKey,
      goods: {
        total_pickups: 0,
        new_pickups: 0,
        updated_pickups: 0,
        unchanged_pickups: 0,
        last_sync: null,
        sync_by: null,
        api_response_count: 0,
      },
      invoices: {
        total_pickups: 0,
        new_pickups: 0,
        updated_pickups: 0,
        unchanged_pickups: 0,
        last_sync: null,
        sync_by: null,
        api_response_count: 0,
      },
      total: {
        total_pickups: 0,
        new_pickups: 0,
        updated_pickups: 0,
        unchanged_pickups: 0,
      },
      last_sync: null,
      sync_by: null,
    };

    // Process goods metadata
    if (goodsMetadataDoc.exists) {
      const goodsData = goodsMetadataDoc.data();
      responseData.goods = {
        total_pickups: goodsData.total_pickups || 0,
        new_pickups: goodsData.new_pickups || 0,
        updated_pickups: goodsData.updated_pickups || 0,
        unchanged_pickups: goodsData.unchanged_pickups || 0,
        last_sync: goodsData.last_sync,
        sync_by: goodsData.sync_by,
        api_response_count: goodsData.api_response_count || 0,
      };
    }

    // Process invoices metadata
    if (invoicesMetadataDoc.exists) {
      const invoicesData = invoicesMetadataDoc.data();
      responseData.invoices = {
        total_pickups: invoicesData.total_pickups || 0,
        new_pickups: invoicesData.new_pickups || 0,
        updated_pickups: invoicesData.updated_pickups || 0,
        unchanged_pickups: invoicesData.unchanged_pickups || 0,
        last_sync: invoicesData.last_sync,
        sync_by: invoicesData.sync_by,
        api_response_count: invoicesData.api_response_count || 0,
      };
    }

    // Calculate totals
    responseData.total = {
      total_pickups: responseData.goods.total_pickups + responseData.invoices.total_pickups,
      new_pickups: responseData.goods.new_pickups + responseData.invoices.new_pickups,
      updated_pickups: responseData.goods.updated_pickups + responseData.invoices.updated_pickups,
      unchanged_pickups: responseData.goods.unchanged_pickups + responseData.invoices.unchanged_pickups,
    };

    // Set overall last sync and sync by (use the most recent)
    const goodsLastSync = responseData.goods.last_sync;
    const invoicesLastSync = responseData.invoices.last_sync;
    
    if (goodsLastSync && invoicesLastSync) {
      responseData.last_sync = goodsLastSync.seconds > invoicesLastSync.seconds ? goodsLastSync : invoicesLastSync;
      responseData.sync_by = goodsLastSync.seconds > invoicesLastSync.seconds ? responseData.goods.sync_by : responseData.invoices.sync_by;
    } else if (goodsLastSync) {
      responseData.last_sync = goodsLastSync;
      responseData.sync_by = responseData.goods.sync_by;
    } else if (invoicesLastSync) {
      responseData.last_sync = invoicesLastSync;
      responseData.sync_by = responseData.invoices.sync_by;
    }

    return {
      success: true,
      data: responseData,
    };
  } catch (error) {
    console.error("Get pickup sync status error:", error);
    throw new Error(`Failed to get pickup sync status: ${error.message}`);
  }
});
