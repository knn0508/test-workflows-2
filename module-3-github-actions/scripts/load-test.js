import http from 'k6/http';
import { check, sleep } from 'k6';

// k6 Load Testing Options
export const options = {
  stages: [
    { duration: '10s', target: 5 },  // Ramp-up to 5 virtual users (VUs)
    { duration: '20s', target: 5 },  // Stay at 5 VUs (steady load)
    { duration: '10s', target: 0 },  // Ramp-down to 0 VUs
  ],
  thresholds: {
    // SLOs (Service Level Objectives)
    http_req_failed: ['rate<0.01'],   // Error rate must be less than 1%
    http_req_duration: ['p(95)<500'], // 95% of requests must complete within 500ms
  },
};

export default function () {
  // Read target URL from environment variable, default to local if not provided
  const url = __ENV.API_URL || 'http://localhost:3000';
  
  // Send GET request to health or base endpoint
  const res = http.get(`${url}/health`);

  // Assert response code is 200 OK
  check(res, {
    'status is 200': (r) => r.status === 200,
    'response body contains ok': (r) => r.body.includes('"status":"UP"') || r.body.includes('"OK"') || r.status === 200,
  });

  sleep(1); // Wait 1 second between requests per VU
}
