package main

import (
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"runtime"
	"sync/atomic"
	"time"
)

var (
	version   = "1.0.0"
	startTime = time.Now()
	ready     int32
)

type HealthResponse struct {
	Status    string `json:"status"`
	Version   string `json:"version"`
	Env       string `json:"environment"`
	Hostname  string `json:"hostname"`
	Uptime    string `json:"uptime"`
	GoVersion string `json:"go_version"`
}

type InfoResponse struct {
	Version     string `json:"version"`
	Environment string `json:"environment"`
	Hostname    string `json:"hostname"`
	BuildDate   string `json:"build_date"`
	CommitSHA   string `json:"commit_sha"`
	GoVersion   string `json:"go_version"`
	GOOS        string `json:"goos"`
	GOARCH      string `json:"goarch"`
	NumCPU      int    `json:"num_cpu"`
}

func getEnv(key, fallback string) string {
	if value, ok := os.LookupEnv(key); ok {
		return value
	}
	return fallback
}

func healthHandler(w http.ResponseWriter, r *http.Request) {
	hostname, _ := os.Hostname()
	resp := HealthResponse{
		Status:    "healthy",
		Version:   version,
		Env:       getEnv("APP_ENV", "unknown"),
		Hostname:  hostname,
		Uptime:    time.Since(startTime).String(),
		GoVersion: runtime.Version(),
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(resp)
}

func readinessHandler(w http.ResponseWriter, r *http.Request) {
	if atomic.LoadInt32(&ready) == 1 {
		w.WriteHeader(http.StatusOK)
		fmt.Fprintln(w, `{"status":"ready"}`)
		return
	}
	w.WriteHeader(http.StatusServiceUnavailable)
	fmt.Fprintln(w, `{"status":"not_ready"}`)
}

func livenessHandler(w http.ResponseWriter, r *http.Request) {
	w.WriteHeader(http.StatusOK)
	fmt.Fprintln(w, `{"status":"alive"}`)
}

func infoHandler(w http.ResponseWriter, r *http.Request) {
	hostname, _ := os.Hostname()
	resp := InfoResponse{
		Version:     version,
		Environment: getEnv("APP_ENV", "unknown"),
		Hostname:    hostname,
		BuildDate:   getEnv("BUILD_DATE", "unknown"),
		CommitSHA:   getEnv("COMMIT_SHA", "unknown"),
		GoVersion:   runtime.Version(),
		GOOS:        runtime.GOOS,
		GOARCH:      runtime.GOARCH,
		NumCPU:      runtime.NumCPU(),
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(resp)
}

func rootHandler(w http.ResponseWriter, r *http.Request) {
	hostname, _ := os.Hostname()
	env := getEnv("APP_ENV", "unknown")
	w.Header().Set("Content-Type", "text/html")
	fmt.Fprintf(w, `<!DOCTYPE html>
<html>
<head><title>Demo App - %s</title>
<style>
  body { font-family: sans-serif; max-width: 600px; margin: 60px auto; background: #f5f5f5; }
  .card { background: white; border-radius: 8px; padding: 30px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }
  h1 { color: #333; } .env { color: #0066cc; font-weight: bold; }
  .meta { color: #666; font-size: 0.9em; margin-top: 20px; }
  a { color: #0066cc; }
</style>
</head>
<body>
  <div class="card">
    <h1>Argo CD GitOps Demo</h1>
    <p>Environment: <span class="env">%s</span></p>
    <p>Version: %s</p>
    <p>Hostname: %s</p>
    <div class="meta">
      <p>Endpoints: <a href="/health">/health</a> | <a href="/info">/info</a> | <a href="/readyz">/readyz</a> | <a href="/livez">/livez</a></p>
    </div>
  </div>
</body>
</html>`, env, env, version, hostname)
}

func loggingMiddleware(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		next(w, r)
		log.Printf("%s %s %s %s", r.Method, r.URL.Path, r.RemoteAddr, time.Since(start))
	}
}

func main() {
	port := getEnv("PORT", "8080")

	// Simulate startup delay for readiness probe testing
	go func() {
		delay := getEnv("STARTUP_DELAY", "2")
		d, _ := time.ParseDuration(delay + "s")
		time.Sleep(d)
		atomic.StoreInt32(&ready, 1)
		log.Printf("Application ready after %s startup delay", d)
	}()

	http.HandleFunc("/", loggingMiddleware(rootHandler))
	http.HandleFunc("/health", loggingMiddleware(healthHandler))
	http.HandleFunc("/info", loggingMiddleware(infoHandler))
	http.HandleFunc("/readyz", loggingMiddleware(readinessHandler))
	http.HandleFunc("/livez", loggingMiddleware(livenessHandler))

	log.Printf("Starting demo-app v%s on port %s (env=%s)",
		version, port, getEnv("APP_ENV", "unknown"))
	if err := http.ListenAndServe(":"+port, nil); err != nil {
		log.Fatalf("Server failed: %v", err)
	}
}
