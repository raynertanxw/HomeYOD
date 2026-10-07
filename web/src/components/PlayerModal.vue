<script setup>
import { ref, computed, watch, onMounted, onUnmounted } from 'vue'

const props = defineProps(['item'])
const emit = defineEmits(['close', 'refresh-library'])

const selectedSub = ref('')
const videoPlayer = ref(null)

// Formatter for the duration metadata
const formatDuration = (seconds) => {
  if (!seconds) return '0:00'
  const m = Math.floor(seconds / 60)
  const s = Math.floor(seconds % 60).toString().padStart(2, '0')
  return `${m}:${s}`
}

// WATCHER: Detect when modal opens/closes to manage state and scroll lock
watch(() => props.item, (newItem) => {
  if (newItem) {
    // Lock background scrolling
    document.body.style.overflow = 'hidden'
    
    // Auto-select first subtitle track
    if (newItem.subtitles?.length) {
      selectedSub.value = newItem.subtitles[0]
    } else {
      selectedSub.value = ''
    }
  } else {
    // Restore background scrolling when closed
    document.body.style.overflow = ''
  }
}, { immediate: true })

const subtitledDownloadUrl = computed(() => {
  if (!props.item || !selectedSub.value) return '#'
  return `/api/media/${props.item.id}/download-subtitled/${selectedSub.value}`
})

const copySourceURL = async () => {
  if (!props.item?.source_url) return
  await navigator.clipboard.writeText(props.item.source_url)
}

const deleteMedia = async () => {
  if (confirm('Are you sure you want to delete this video?')) {
    await fetch(`/api/media/${props.item.id}`, { method: 'DELETE' })
    emit('refresh-library')
    closeModal()
  }
}

const closeModal = () => {
  if (videoPlayer.value) videoPlayer.value.pause()
  emit('close')
}

// ESC KEY HANDLER
const handleKeydown = (e) => {
  if (e.key === 'Escape' && props.item) {
    closeModal()
  }
}

onMounted(() => {
  window.addEventListener('keydown', handleKeydown)
})

onUnmounted(() => {
  window.removeEventListener('keydown', handleKeydown)
  // Failsafe: Ensure scrolling is restored if component forcefully unmounts
  document.body.style.overflow = ''
})
</script>

<template>
  <div class="modal active" v-if="item" @click.self="closeModal">
    <div class="modal-content">
      <button class="modal-close" @click="closeModal">&times;</button>
      
      <!-- Metadata Header -->
      <div class="modal-header" style="margin-bottom: 12px; padding-right: 24px;">
        <h3 style="margin-bottom: 4px; line-height: 1.3;">{{ item.title }}</h3>
        <div style="display: flex; gap: 12px; font-size: 0.85rem; color: var(--text-muted); flex-wrap: wrap;">
          <span v-if="item.uploader">👤 {{ item.uploader }}</span>
          <span v-if="item.file_size">💾 {{ (item.file_size / (1024 * 1024)).toFixed(1) }} MB</span>
          <span v-if="item.duration">⏱️ {{ formatDuration(item.duration) }}</span>
        </div>
      </div>

      <div class="source-url-row" v-if="item.source_url">
        <span class="source-url-text">{{ item.source_url }}</span>
        <button class="btn btn-secondary btn-sm" @click="copySourceURL">Copy Link</button>
      </div>

      <video ref="videoPlayer" controls playsinline preload="metadata" :src="`/api/media/${item.id}/stream`" :poster="`/api/media/${item.id}/thumbnail`" style="width: 100%; margin-top: 12px;">
        <track v-for="lang in item.subtitles" :key="lang" kind="subtitles" :label="lang.toUpperCase()" :srclang="lang" :src="`/api/media/${item.id}/subtitles/${lang}`">
      </video>

      <div class="modal-actions">
        <div class="sub-download-group" v-if="item.subtitles?.length">
          <select v-model="selectedSub">
            <option v-for="lang in item.subtitles" :key="lang" :value="lang">{{ lang }}</option>
          </select>
          <a :href="subtitledDownloadUrl" class="btn btn-secondary" :download="`${item.title}_${selectedSub}.mp4`" target="_blank">Download with Subtitles</a>
        </div>

        <div class="primary-actions">
          <a :href="`/api/media/${item.id}/stream`" class="btn" :download="`${item.title}.mp4`" target="_blank">Download Video</a>
          <button class="btn btn-danger" @click="deleteMedia">Delete Video</button>
        </div>
      </div>
    </div>
  </div>
</template>