package core

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func mediaTestRequest(t *testing.T, credentials *MediaCredentials) *http.Request {
	t.Helper()
	request, err := http.NewRequest(http.MethodGet, "https://media.example.invalid/video.mp4", nil)
	if err != nil {
		t.Fatal(err)
	}
	mediaRequestHeaders(request, "https://www.example.invalid/watch/1")
	if err := credentials.apply(request); err != nil {
		t.Fatal(err)
	}
	return request
}

func TestMediaCredentialsKeepFetchMetadataByDefault(t *testing.T) {
	request := mediaTestRequest(t, &MediaCredentials{})
	if request.Header.Get("Sec-Fetch-Mode") != "cors" || request.Header.Get("Sec-Fetch-Dest") != "empty" {
		t.Fatalf("默认应保留 Sec-Fetch 头，得到 %v", request.Header)
	}
}

func TestMediaCredentialsOmitFetchMetadata(t *testing.T) {
	var media jsMedia
	if err := json.Unmarshal([]byte(`{"credentials":{"omitFetchMetadata":true}}`), &media); err != nil {
		t.Fatal(err)
	}
	credentials := media.providerMedia().Credentials
	request := mediaTestRequest(t, credentials)
	for _, name := range []string{"Sec-Fetch-Mode", "Sec-Fetch-Dest"} {
		if value, ok := request.Header[name]; ok {
			t.Fatalf("声明 omitFetchMetadata 后不应发送 %s，得到 %q", name, value)
		}
	}
	if !moduleMedia(media.providerMedia()).Credentials.OmitFetchMetadata {
		t.Fatal("回传给模块时丢失 omitFetchMetadata")
	}
}

func TestMediaRequestRetriesGatewayTimeoutOnce(t *testing.T) {
	attempts := 0
	server := httptest.NewServer(http.HandlerFunc(func(writer http.ResponseWriter, request *http.Request) {
		attempts++
		if attempts == 1 {
			http.Error(writer, "gateway timeout", http.StatusGatewayTimeout)
			return
		}
		_, _ = writer.Write([]byte("ok"))
	}))
	defer server.Close()
	downloader := &Downloader{client: server.Client()}
	request, err := http.NewRequest(http.MethodGet, server.URL+"/index.m3u8", nil)
	if err != nil {
		t.Fatal(err)
	}
	response, err := downloader.doMediaRequestWithClient(request, server.Client())
	if err != nil {
		t.Fatalf("transient 504 should be retried: %v", err)
	}
	defer response.Body.Close()
	body, _ := io.ReadAll(response.Body)
	if response.StatusCode != http.StatusOK || string(body) != "ok" || attempts != 2 {
		t.Fatalf("unexpected retry result: status=%d body=%q attempts=%d", response.StatusCode, body, attempts)
	}
}

func TestRegionDeniedResponseExplainsBlock(t *testing.T) {
	response := &http.Response{Header: make(http.Header)}
	reason := catalogResponseBlockReason(response, []byte("The region has been denied."))
	if !strings.Contains(reason, "地区") {
		t.Fatalf("expected region-denied explanation, got %q", reason)
	}
}
