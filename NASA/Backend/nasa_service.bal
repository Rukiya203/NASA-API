import ballerina/http;
import ballerina/io;
import ballerina/jwt;


const project_id = "connect-model";
final http:Client nasaApiClient = check new ("https://api.nasa.gov", cache = {enabled: true, isShared: true},timeout = 240);

json serviceAccountJson = check io:fileReadJson("C:/Users/rukshan/Desktop/NASA/Backend/connect-model-firebase-adminsdk-fbsvc-7814bc6389.json");
string clientEmail = check serviceAccountJson.client_email;

// HTTP clients
final http:Client firebaseApiClient = check new ("https://fcm.googleapis.com");
final http:Client tokenClient = check new ("https://oauth2.googleapis.com");


// Function to generate JWT and exchange for access token
function getAccessToken() returns string|error {
    io:println("Generating new access token...");
    

 
   
    
    // Create JWT issuer config
    jwt:IssuerConfig issuerConfig = {
        issuer: clientEmail,
        audience: "https://oauth2.googleapis.com/token",
        expTime: 3600,
         customClaims: {
            "scope": "https://www.googleapis.com/auth/firebase.messaging"
        },
        signatureConfig: {
            algorithm: jwt:RS256,
            config: {
                keyFile: "C:/Users/rukshan/Desktop/NASA/Backend/private.key"
            }
        }
    };
    
    // Issue JWT
    string assertion = check jwt:issue(issuerConfig);
    
    // Exchange JWT for access token
    string requestBody = string `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=${assertion}`;
    
    http:Response tokenResponse = check tokenClient->post("/token", requestBody, 
        mediaType = "application/x-www-form-urlencoded"
    );
    
    if tokenResponse.statusCode != 200 {
        json errorPayload = check tokenResponse.getJsonPayload();
        io:println("Token exchange failed: " + errorPayload.toString());
        return error("Failed to get access token: " + errorPayload.toString());
    }
    
    json tokenPayload = check tokenResponse.getJsonPayload();
    string accessToken = check tokenPayload.access_token;
    io:println("token is "+accessToken);
    
    io:println("Access token generated successfully");
    return accessToken;
}






    

    
    
  

@http:ServiceConfig {
    cors: {
        allowOrigins: ["*"]
    }
}

type DateRequest record {
    string start_date;
    string end_date;
    float latitude;
    float longitude;
};

type LatLong record {
    float latitude;
    float longitude;
    string today_date;
};

type FCMDetails record {
    string token ;
};

service / on new http:Listener(8080) {


   resource function get nasaData() returns json|error {
    io:println("--- Debugging Request ---");
    
    // Call NASA API
    http:Response|error response = nasaApiClient->/planetary/apod.get(api_key = "gxcreBhrZn4i4b5bcPYzVJZRzZRyDlLD5laDTs5x");

    if response is error {
        // This will print the exact reason for the 408/504
        io:println("CRITICAL ERROR: ", response.message());
        io:println("ERROR DETAIL: ", response.detail().toString());
        return response;
    }

    io:println("NASA responded with Status Code: " + response.statusCode.toString());

    if response.statusCode != 200 {
        // Try to see the text body of the error
        string errorBody = check response.getTextPayload();
        io:println("NASA Error Body: " + errorBody);
    }


    return check response.getJsonPayload();
}

    resource  function post registerToken(@http:Payload FCMDetails request) returns json|error {
        io:println("Received token is "+request.token);

        // This is the FCM v1 JSON structure
    json fcmPayload = {
        "message": {
            "token": request.token,
            "notification": {
                "title": "NASA Station Alert",
                "body": "Object " + "Rukshan" + " is entering your sector."
            }
        }
    };

    http:Response resp = check firebaseApiClient->post("/v1/projects/" + project_id + "/messages:send",fcmPayload,
       headers ={"Authorization": "Bearer " + check getAccessToken()});

     io:println("FCM Notification Sent. Status: " + resp.statusCode.toString());

     json|error payload = check resp.getJsonPayload();
     return payload;
        
    }

    resource function post getLatitudeAndLongtutude(@http:Payload LatLong request) returns json|error {
        io:println("Received Latitude: " + request.latitude.toString() + " Longitude: " + request.longitude.toString() + " Date: " + request.today_date);
        return {"latitude": request.latitude, "longitude": request.longitude, "today_date": request.today_date};
    }

    resource function post Dates(@http:Payload DateRequest request) returns json|error {
        io:println("Received date request: " + request.start_date + " to " + request.end_date + " Lat: " + request.latitude.toString() + " Long: " + request.longitude.toString());
        
        http:Response response = check nasaApiClient->/neo/rest/v1/feed.get(start_date = request.start_date, end_date = request.end_date, api_key = "DEMO_KEY");
        if response.statusCode != 200 {
            io:println("NASA API error: " + response.statusCode.toString());
            if response.statusCode == 429 {
                io:println("NASA API rate limit exceeded.");
                return {"error": "Rate limit exceeded - try again later", "status": response.statusCode};
            }
            return {"error": "NASA API failed", "status": response.statusCode};
        } else {
            io:println("NASA Asteroids data fetched successfully.");
        }

        json|error payload = check response.getJsonPayload();
        return payload;
    }

    resource function get retriveAstriods() returns json|error {
        io:println("Fetching NASA Asteroids data...");

        http:Response response = check nasaApiClient->/neo/rest/v1/feed.get(start_date = "2026-01-01", end_date = "2026-01-07", api_key = "xUozO8T8UdtM4a2Aya9CDbmgN5lle9aKP4PAl7dK");
        if response.statusCode != 200 {
            io:println("NASA API error: " + response.statusCode.toString());
            if response.statusCode == 429 {
                io:println("NASA API rate limit exceeded.");
                return {"error": "Rate limit exceeded - try again later", "status": response.statusCode};
            }
            return {"error": "NASA API failed", "status": response.statusCode};
        } else {
            io:println("NASA Asteroids data fetched successfully.");
        }

        json|error payload = check response.getJsonPayload();
        return payload;
    }
}