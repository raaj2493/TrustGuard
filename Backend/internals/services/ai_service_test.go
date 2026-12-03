package services

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestAnalyzeContent_GroqPrimarySuccess(t *testing.T) {
	groqCalled := false
	geminiCalled := false

	groqSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		groqCalled = true
		if got := r.Header.Get("Authorization"); got != "Bearer test-groq-key" {
			t.Fatalf("expected Bearer test-groq-key, got %q", got)
		}
		_ = json.NewEncoder(w).Encode(map[string]interface{}{
			"choices": []map[string]interface{}{
				{
					"message": map[string]string{
						"content": `{"prediction":"Verified / Real","confidence":95,"reason":"Verified via Groq","metrics":{"trust_score":95,"toxicity":0,"spam":0,"clickbait":0},"flagged_sentences":[]}`,
					},
				},
			},
		})
	}))
	defer groqSrv.Close()

	geminiSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		geminiCalled = true
		w.WriteHeader(http.StatusInternalServerError)
	}))
	defer geminiSrv.Close()

	origGroq, origGemini := groqEndpoint, geminiEndpoint
	groqEndpoint, geminiEndpoint = groqSrv.URL, geminiSrv.URL
	defer func() {
		groqEndpoint, geminiEndpoint = origGroq, origGemini
	}()

	t.Setenv("GROQ_API_KEY", "test-groq-key")
	t.Setenv("GEMINI_API_KEY", "test-gemini-key")

	res, err := AnalyzeContent("Water boils at 100C.")
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if !groqCalled {
		t.Fatal("expected Groq primary to be called")
	}
	if geminiCalled {
		t.Fatal("did not expect Gemini secondary to be called when Groq succeeds")
	}
	if res.Prediction != "Verified / Real" || res.Confidence != 95 {
		t.Fatalf("unexpected result: %+v", res)
	}
}

func TestAnalyzeContent_FallbackToGemini(t *testing.T) {
	groqCalled := false
	geminiCalled := false

	groqSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		groqCalled = true
		w.WriteHeader(http.StatusTooManyRequests)
		_ = json.NewEncoder(w).Encode(map[string]interface{}{"error": "rate limited"})
	}))
	defer groqSrv.Close()

	geminiSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		geminiCalled = true
		_ = json.NewEncoder(w).Encode(map[string]interface{}{
			"candidates": []map[string]interface{}{
				{
					"content": map[string]interface{}{
						"parts": []map[string]string{
							{
								"text": `{"prediction":"Fake News / Misinformation","confidence":88,"reason":"Fallback via Gemini","metrics":{"trust_score":15,"toxicity":5,"spam":10,"clickbait":80},"flagged_sentences":[]}`,
							},
						},
					},
				},
			},
		})
	}))
	defer geminiSrv.Close()

	origGroq, origGemini := groqEndpoint, geminiEndpoint
	groqEndpoint, geminiEndpoint = groqSrv.URL, geminiSrv.URL
	defer func() {
		groqEndpoint, geminiEndpoint = origGroq, origGemini
	}()

	t.Setenv("GROQ_API_KEY", "test-groq-key")
	t.Setenv("GEMINI_API_KEY", "test-gemini-key")

	res, err := AnalyzeContent("Moon is made of cheese.")
	if err != nil {
		t.Fatalf("expected fallback to succeed, got %v", err)
	}
	if !groqCalled || !geminiCalled {
		t.Fatalf("expected both Groq (%v) and Gemini (%v) to be called", groqCalled, geminiCalled)
	}
	if res.Prediction != "Fake News / Misinformation" || res.Confidence != 88 {
		t.Fatalf("unexpected fallback result: %+v", res)
	}
}
