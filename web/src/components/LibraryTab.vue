<script setup>
import { ref, onMounted } from 'vue'

const searchQuery = ref('')
const mediaItems = ref([])
const emit = defineEmits(['play'])

const loadLibrary = async () => {
  const res = await fetch(`/api/media?query=${encodeURIComponent(searchQuery.value)}`)
  const data = await res.json()
  mediaItems.value = data.items || []
}

const formatDuration = (seconds) => {
  const m = Math.floor(seconds / 60)
  const s = Math.floor(seconds % 60).toString().padStart(2, '0')
  return `${m}:${s}`
}

onMounted(loadLibrary)
</script>

<template>
  <div>
    <div class="library-controls">
      <input class="search-input" v-model="searchQuery" @input="loadLibrary" type="text" placeholder="Search library...">
      <button class="btn" @click="loadLibrary">Refresh</button>
    </div>
    
    <div class="media-grid">
      <div v-for="item in mediaItems" :key="item.id" class="media-card" @click="emit('play', item)">
        <div class="thumb-wrapper">
          <img :src="`/api/media/${item.id}/thumbnail`" :alt="item.title" @error="e => e.target.style.display='none'">
          <span class="duration-badge">{{ formatDuration(item.duration) }}</span>
        </div>
        <div class="media-card-body">
          <div class="media-card-title">{{ item.title }}</div>
          <div class="media-card-meta">
            <span>{{ item.uploader || 'Unknown' }}</span>
            <span>{{ (item.file_size / (1024 * 1024)).toFixed(1) }} MB</span>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>