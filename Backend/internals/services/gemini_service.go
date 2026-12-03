package services

import (
	"bytes"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"strings"
	"time"
)

type Metrics struct {
	TrustScore int `json:"trust_score"`
	Toxicity   int `json:"toxicity"`
	Spam       int `json:"spam"`
	Clickbait  int `json:"clickbait"`
}

type FlaggedSentence struct {
	Sentence string `json:"sentence"`
	Category string `json:"category"` // "unverified", "toxic", "clickbait", "sensational"
	Reason   string `json:"reason"`
}

type SourceCitation struct {
	Title string `json:"title"`
	URL   string `json:"url"`
}

type AIResponse struct {
	Prediction       string            `json:"prediction"`
	Confidence       int               `json:"confidence"`
	Reason           string            `json:"reason"`
	Metrics          Metrics           `json:"metrics"`
	FlaggedSentences []FlaggedSentence `json:"flagged_sentences"`
	Sources          []SourceCitation  `json:"sources"`
	SearchQueries    []string          `json:"search_queries"`
	ScrapedTitle     string            `json:"scraped_title,omitempty"`
	ScrapedURL       string            `json:"scraped_url,omitempty"`
}

var (
	groqEndpoint       = "https://api.groq.com/openai/v1/chat/completions"
	groqModelsEndpoint = "https://api.groq.com/openai/v1/models"
	geminiEndpoint     = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"
	aiHTTPClient       = &http.Client{Timeout: 30 * time.Second}
)

// AnalyzeContent uses Groq as the primary AI provider and falls back to Gemini
// if GROQ_API_KEY is missing or the Groq request fails.
func AnalyzeContent(text string) (*AIResponse, error) {
	if strings.TrimSpace(os.Getenv("GROQ_API_KEY")) != "" {
		res, err := AnalyzeWithGroq(text)
		if err == nil {
			return res, nil
		}
		log.Printf("Groq primary failed, falling back to Gemini: %v", err)
	}

	res, err := AnalyzeWithGemini(text)
	if err != nil {
		return nil, err
	}
	return res, nil
}

func buildAnalysisPrompt(text string) string {
	return `
You are an advanced AI misinformation and content safety detector with live web grounding.
Use Google Search to fact-check any claims against credible news, scientific consensus, or primary sources.

Analyze the following text and return a JSON object with:
1. "prediction": Choose the single most accurate category from:
   - "Verified / Real" (factually accurate and trustworthy)
   - "Common Myth / Misconception" (harmless factual inaccuracy, urban legend, or popular misconception)
   - "Fake News / Misinformation" (misleading or false news article)
   - "Dangerous Scam" (phishing, malicious scam, or dangerous health/security threat)
2. "confidence": confidence score (0-100)
3. "reason": short overall summary of the analysis explaining why the text is or is not trustworthy
4. "metrics": object containing:
   - "trust_score": integer score 0-100 (100 = completely trustworthy, ~30-40 = myth/misconception, 0 = severe scam)
   - "toxicity": integer score 0-100 (100 = highly toxic/harmful)
   - "spam": integer score 0-100 (100 = definite spam)
   - "clickbait": integer score 0-100 (100 = highly exaggerated/clickbait)
5. "flagged_sentences": array of objects for suspicious or problematic sentences in the text:
   - "sentence": exact substring of sentence from the text
   - "category": one of ["unverified", "toxic", "clickbait", "sensational"]
   - "reason": concise explanation why this sentence was flagged

Return ONLY raw valid JSON (no markdown formatting, no text before or after):

{
  "prediction": "Fake News / Misinformation",
  "confidence": 85,
  "reason": "Contains unverified claims and clickbait wording.",
  "metrics": {
    "trust_score": 25,
    "toxicity": 10,
    "spam": 15,
    "clickbait": 75
  },
  "flagged_sentences": [
    {
      "sentence": "exact sentence here",
      "category": "clickbait",
      "reason": "Exaggerated headline wording"
    }
  ]
}

Text:
` + text
}

func parseAIResponseJSON(textResponse string) (*AIResponse, error) {
	textResponse = strings.TrimSpace(textResponse)
	textResponse = strings.TrimPrefix(textResponse, "```json")
	textResponse = strings.TrimPrefix(textResponse, "```")
	textResponse = strings.TrimSuffix(textResponse, "```")
	textResponse = strings.TrimSpace(textResponse)

	var aiResp AIResponse
	if err := json.Unmarshal([]byte(textResponse), &aiResp); err != nil {
		return nil, fmt.Errorf("failed to parse AI JSON: %v, raw text: %s", err, textResponse)
	}

	if aiResp.FlaggedSentences == nil {
		aiResp.FlaggedSentences = []FlaggedSentence{}
	}
	aiResp.Sources = []SourceCitation{}
	aiResp.SearchQueries = []string{}
	return &aiResp, nil
}

// AnalyzeWithGroq analyzes text using Groq's OpenAI-compatible chat completions API.
func AnalyzeWithGroq(text string) (*AIResponse, error) {
	apiKey := strings.TrimSpace(os.Getenv("GROQ_API_KEY"))
	if apiKey == "" {
		return nil, fmt.Errorf("GROQ_API_KEY is not set")
	}

	model := strings.TrimSpace(os.Getenv("GROQ_MODEL"))
	if model == "" {
		model = "llama-3.1-8b-instant"
	}

	res, status, err := callGroqModel(apiKey, model, text)
	if err == nil {
		return res, nil
	}

	// If the default/configured model is not available on this Groq account, discover an enabled chat model and retry once.
	if status == http.StatusNotFound {
		if fallbackModel, discoverErr := discoverGroqChatModel(apiKey, model); discoverErr == nil {
			log.Printf("Groq model %q unavailable, retrying with %q", model, fallbackModel)
			res, _, retryErr := callGroqModel(apiKey, fallbackModel, text)
			if retryErr == nil {
				return res, nil
			}
			return nil, retryErr
		} else {
			return nil, fmt.Errorf("%w (model discovery failed: %v)", err, discoverErr)
		}
	}

	return nil, err
}

func discoverGroqChatModel(apiKey, excludeModel string) (string, error) {
	req, err := http.NewRequest("GET", groqModelsEndpoint, nil)
	if err != nil {
		return "", err
	}
	req.Header.Set("Authorization", "Bearer "+apiKey)

	resp, err := aiHTTPClient.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()

	var payload struct {
		Data []struct {
			ID string `json:"id"`
		} `json:"data"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&payload); err != nil {
		return "", err
	}
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("status %d", resp.StatusCode)
	}

	var available []string
	for _, m := range payload.Data {
		id := strings.ToLower(m.ID)
		if m.ID == "" || m.ID == excludeModel {
			continue
		}
		if strings.Contains(id, "whisper") || strings.Contains(id, "tts") || strings.Contains(id, "guard") || strings.Contains(id, "embed") || strings.Contains(id, "safeguard") {
			continue
		}
		available = append(available, m.ID)
	}
	if len(available) == 0 {
		return "", fmt.Errorf("no chat models enabled in Groq account (total models: %d)", len(payload.Data))
	}
	return available[0], nil
}

func callGroqModel(apiKey, model, text string) (*AIResponse, int, error) {
	requestBody := map[string]interface{}{
		"model": model,
		"messages": []map[string]string{
			{
				"role":    "system",
				"content": "You are an AI misinformation and content safety detector. Respond with valid JSON only.",
			},
			{
				"role":    "user",
				"content": buildAnalysisPrompt(text),
			},
		},
		"temperature":     0.1,
		"response_format": map[string]string{"type": "json_object"},
	}

	jsonData, err := json.Marshal(requestBody)
	if err != nil {
		return nil, 0, err
	}

	req, err := http.NewRequest("POST", groqEndpoint, bytes.NewBuffer(jsonData))
	if err != nil {
		return nil, 0, err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+apiKey)

	resp, err := aiHTTPClient.Do(req)
	if err != nil {
		return nil, 0, err
	}
	defer resp.Body.Close()

	var raw map[string]interface{}
	if err := json.NewDecoder(resp.Body).Decode(&raw); err != nil {
		return nil, resp.StatusCode, fmt.Errorf("failed to decode Groq response: %v", err)
	}

	if resp.StatusCode != http.StatusOK {
		return nil, resp.StatusCode, fmt.Errorf("Groq API error (%d): %v", resp.StatusCode, raw)
	}

	choices, ok := raw["choices"].([]interface{})
	if !ok || len(choices) == 0 {
		return nil, resp.StatusCode, fmt.Errorf("no choices found in Groq response")
	}

	firstChoice, ok := choices[0].(map[string]interface{})
	if !ok {
		return nil, resp.StatusCode, fmt.Errorf("invalid Groq choice structure")
	}

	message, ok := firstChoice["message"].(map[string]interface{})
	if !ok {
		return nil, resp.StatusCode, fmt.Errorf("invalid Groq message structure")
	}

	textResponse, ok := message["content"].(string)
	if !ok {
		return nil, resp.StatusCode, fmt.Errorf("content not found in Groq response")
	}

	parsed, err := parseAIResponseJSON(textResponse)
	if err != nil {
		return nil, resp.StatusCode, err
	}
	return parsed, resp.StatusCode, nil
}

func AnalyzeWithGemini(text string) (*AIResponse, error) {
	apiKey := os.Getenv("GEMINI_API_KEY")
	url := fmt.Sprintf("%s?key=%s", geminiEndpoint, apiKey)

	prompt := buildAnalysisPrompt(text)

	requestBody := map[string]interface{}{
		"contents": []map[string]interface{}{
			{
				"parts": []map[string]string{
					{"text": prompt},
				},
			},
		},
		"tools": []map[string]interface{}{
			{
				"google_search": map[string]interface{}{},
			},
		},
	}

	jsonData, _ := json.Marshal(requestBody)

	req, _ := http.NewRequest("POST", url, bytes.NewBuffer(jsonData))
	req.Header.Set("Content-Type", "application/json")

	resp, err := aiHTTPClient.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	// Step 1: decode full response
	var raw map[string]interface{}
	err = json.NewDecoder(resp.Body).Decode(&raw)
	if err != nil {
		return nil, fmt.Errorf("failed to decode response: %v", err)
	}

	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("API error: %v", raw)
	}

	// Step 2: extract text safely
	candidates, ok := raw["candidates"].([]interface{})
	if !ok || len(candidates) == 0 {
		return nil, fmt.Errorf("no candidates found in response")
	}

	firstCandidate, ok := candidates[0].(map[string]interface{})
	if !ok {
		return nil, fmt.Errorf("invalid candidate structure")
	}

	content, ok := firstCandidate["content"].(map[string]interface{})
	if !ok {
		return nil, fmt.Errorf("invalid content structure")
	}

	parts, ok := content["parts"].([]interface{})
	if !ok || len(parts) == 0 {
		return nil, fmt.Errorf("invalid parts structure")
	}

	textResponse, ok := parts[0].(map[string]interface{})["text"].(string)
	if !ok {
		return nil, fmt.Errorf("text response not found")
	}

	// Step 3: convert string JSON → struct
	parsed, err := parseAIResponseJSON(textResponse)
	if err != nil {
		return nil, err
	}
	aiResp := *parsed

	// Step 4: Extract Google Search Grounding Metadata & Citations
	if groundingMeta, ok := firstCandidate["groundingMetadata"].(map[string]interface{}); ok {
		// Extract live web search queries
		if queriesRaw, ok := groundingMeta["webSearchQueries"].([]interface{}); ok {
			for _, q := range queriesRaw {
				if qStr, ok := q.(string); ok && qStr != "" {
					aiResp.SearchQueries = append(aiResp.SearchQueries, qStr)
				}
			}
		}

		// Extract authoritative sources cited
		if chunksRaw, ok := groundingMeta["groundingChunks"].([]interface{}); ok {
			seenURLs := make(map[string]bool)
			for _, chunk := range chunksRaw {
				if chunkMap, ok := chunk.(map[string]interface{}); ok {
					if webMap, ok := chunkMap["web"].(map[string]interface{}); ok {
						uri, _ := webMap["uri"].(string)
						title, _ := webMap["title"].(string)
						if uri != "" && !seenURLs[uri] {
							seenURLs[uri] = true
							if title == "" {
								title = uri
							}
							aiResp.Sources = append(aiResp.Sources, SourceCitation{
								Title: title,
								URL:   uri,
							})
						}
					}
				}
			}
		}
	}

	return &aiResp, nil
}