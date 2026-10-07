<script setup>
import { ref, onMounted, onUnmounted } from 'vue'

const url = ref('')
const isQuickDownloading = ref(false)
const activeDownloads = ref([])
let pollingTimer = null

const fetchDownloadStatuses = async () => {
  try {
    const res = await fetch('/api/downloads/status')
    if (res.ok) activeDownloads.value = await res.json()
  } catch (err) {
    console.error("Polling error:", err)
  }
}

const quickDownload = async () => {
  const targetUrl = url.value.trim()
  if (!targetUrl) return

  isQuickDownloading.value = true
  try {
    // 1. Inspect the URL silently
    const inspectRes = await fetch('/api/inspect', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ url: targetUrl })
    })
    const inspectData = await inspectRes.json()
    
    if (inspectRes.status === 409 || inspectData.already_exists) {
      alert(`This video: "${inspectData.title}" is already in your media library.`)
      return
    }
    if (!inspectRes.ok) {
      alert('Error parsing URL, please check the url is valid video link')
      return
    }
    
    // 2. Start the download automatically
    const dlRes = await fetch('/api/downloads', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        url: targetUrl,
        title: inspectData.title || ''
      })
    })
    const dlData = await dlRes.json()
    
    if (dlRes.status === 409 || dlData.already_exists) {
      alert(`This video: "${inspectData.title}" is already queued for download or currently downloading.`)
      url.value = ''
      return
    }
    if (!dlRes.ok) {
      alert(dlData.error || 'Failed to start download.')
      return
    }
    
    // Success: clear input and refresh
    url.value = ''
    fetchDownloadStatuses()

  } catch (err) {
    console.error("Quick download error:", err)
    alert('An error occurred processing your download request.')
  } finally {
    isQuickDownloading.value = false
  }
}

const cancelDownload = async (jobId) => {
  try {
    await fetch(`/api/downloads/${jobId}/cancel`, { method: 'POST' })
    fetchDownloadStatuses()
  } catch (err) {
    console.error("Failed to cancel:", err)
  }
}

// Fallback message handler if the backend leaves the message empty
const getDownloadMetaText = (job) => {
  if (job.message) return job.message
  if (job.stage?.toLowerCase() === 'cancelled') return 'Job cancelled by user'
  if (job.stage?.toLowerCase() === 'failed') return 'Error occurred during processing'
  return ''
}

onMounted(() => {
  fetchDownloadStatuses()
  pollingTimer = setInterval(fetchDownloadStatuses, 1000)
})

onUnmounted(() => {
  clearInterval(pollingTimer)
})
</script>

<template>
  <div>
    <div class="card">
      <h2>Download Media</h2>
      <div class="input-group">
        <input v-model="url" type="text" placeholder="Paste YouTube video URL..." @keyup.enter="quickDownload" />
        <button class="btn" @click="quickDownload" :disabled="isQuickDownloading">
          <span v-if="isQuickDownloading" class="spinner"></span> 
          <span v-else>Quick Download</span>
          <span v-if="isQuickDownloading" style="margin-left: 8px;">Checking...</span>
        </button>
      </div>
    </div>

    <div class="card">
      <h2>Active & Recent Downloads</h2>
      <div id="downloads-list">
        <p v-if="!activeDownloads || activeDownloads.length === 0" style="color: var(--text-muted); font-size: 0.9rem;">
          No active downloads.
        </p>
        <div v-for="job in activeDownloads" :key="job.job_id" class="download-item">
          <div class="download-title-row" style="margin-bottom: 2px;">
            <div class="download-title-text">{{ job.title || 'Initializing...' }}</div>
            <button 
              v-if="['queued', 'inspecting', 'downloading', 'processing'].includes(job.stage?.toLowerCase())"
              class="btn btn-danger btn-sm" 
              @click="cancelDownload(job.job_id)">
              Cancel
            </button>
          </div>
          
          <div v-if="job.source_url" style="font-size: 0.75rem; color: var(--text-muted); margin-bottom: 8px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis;">
            {{ job.source_url }}
          </div>

          <div class="download-header">
            <span>
              <template v-if="job.stage === 'cancelled'">CANCELLED ({{ (job.progress || 0).toFixed(1) }}%)</template>
              <template v-else-if="job.stage === 'failed'">FAILED ({{ (job.progress || 0).toFixed(1) }}%)</template>
              <template v-else-if="job.stage === 'downloading'">DOWNLOADING: {{ (job.progress || 0).toFixed(1) }}%</template>
              <template v-else-if="job.stage === 'processing'">PROCESSING: {{ (job.progress || 0).toFixed(1) }}%</template>
              <template v-else-if="job.stage === 'inspecting'">INSPECTING: {{ (job.progress || 0).toFixed(1) }}%</template>
              <template v-else-if="job.stage === 'completed'">COMPLETED</template>
              <template v-else>{{ job.stage?.toUpperCase() || 'INITIALIZING' }}...</template>
            </span>
            <span>{{ getDownloadMetaText(job) }}</span>
          </div>
          <div class="progress-bar-bg">
            <div class="progress-bar-fill" 
                 :class="{ 
                   'active': ['queued', 'inspecting', 'downloading', 'processing'].includes(job.stage?.toLowerCase()),
                   'stage-failed': job.stage === 'failed',
                   'stage-cancelled': job.stage === 'cancelled'
                 }" 
                 :style="{ width: `${job.progress || 0}%` }">
            </div>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>