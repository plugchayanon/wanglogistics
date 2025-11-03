
format สำหรับ post ขึ้นของ
{
    "userId": "1224",                                 // พนักงานที่ทำรายการ 
    "routeCode": "L9",                                // รหัสเส้นทาง
  "location": {  (optional)
    "latitude": 7.0308671,
    "longitude": 100.4775622
  },
  "customers": [
    {
      "memCode": "04342",                            // รหัสร้าน
      "invoice": 0,
      "shipments": [
        {
          "shipmentNo": "04342/1-1/1263188",
          "status": "shipped"
        },
        {
          "shipmentNo": "04342/1-1/1263192",
          "status": "shipped"
        }
      ],
    }
    {
      "memCode": "04344",
      "invoice": 0,
      "shipments": [
        {
          "shipmentNo": "04344/1-1/1263196",
          "status": "shipped"
        }
      ],
    }
  ],
}

format สำหรับ put โอนงานขึ้นของ
{
    "transferredBy": "1224",                           // พนักงานที่รับโอนงาน
    "transferredFrom": "1097",                          // โอนงาน
    "routeCode": "L9",                                  // รหัสเส้นทาง
  "location": {  (optional)
    "latitude": 7.0308671,
    "longitude": 100.4775622
  },
  "customers": [
    {
      "memCode": "04342",                            // รหัสร้าน
      "invoice": 0,
      "shipments": [
        {
          "shipmentNo": "04342/1-1/1263188",
          "status": "shipped"
        },
        {
          "shipmentNo": "04342/1-1/1263192",
          "status": "shipped"
        }
      ],
    }
    {
      "memCode": "04344",
      "invoice": 0,
      "shipments": [
        {
          "shipmentNo": "04344/1-1/1263196",
          "status": "shipped"
        }
      ],
    }
  ],
}


format สำหรับ confirm การส่งของ
POST /API/1061/confirm.php HTTP/1.1
Host: www.wangpharma.com


Content-Type: multipart/form-data; boundary=----WebKitFormBoundary7MA4YWxkTrZu0gW

------WebKitFormBoundary7MA4YWxkTrZu0gW
Content-Disposition: form-data; name="data"

{"userId":"1224","routeCode":"L9","location":{"latitude":7.0308671,"longitude":100.4775622},
"delivery":{"customer":{"memCode":"04342"},"shipments":[{"shipmentNo":"04342/1-1/1263188","status":"delivered"},
{"shipmentNo":"04342/1-1/1263192","status":"delivered"}]}}
------WebKitFormBoundary7MA4YWxkTrZu0gW
Content-Disposition: form-data; name="packagePhotos[]"; filename="package_1_1730534567890.jpg"
Content-Type: image/jpeg

<binary JPEG data>
------WebKitFormBoundary7MA4YWxkTrZu0gW
Content-Disposition: form-data; name="packagePhotos[]"; filename="package_2_1730534568901.jpg"
Content-Type: image/jpeg

<binary JPEG data>
------WebKitFormBoundary7MA4YWxkTrZu0gW
Content-Disposition: form-data; name="storePhotos[]"; filename="store_1_1730534589012.jpg"
Content-Type: image/jpeg

<binary JPEG data>
------WebKitFormBoundary7MA4YWxkTrZu0gW
Content-Disposition: form-data; name="signature"; filename="signature_1730534601234.png"
Content-Type: image/png

<binary PNG data>
------WebKitFormBoundary7MA4YWxkTrZu0gW--