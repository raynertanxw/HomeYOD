<script setup>
import { ref } from 'vue'
import './assets/main.css' // Global styles
import DownloaderTab from './components/DownloaderTab.vue'
import LibraryTab from './components/LibraryTab.vue'
import PlayerModal from './components/PlayerModal.vue'

const activeTab = ref('downloader')
const playingItem = ref(null)
const libraryRef = ref(null)

const handlePlay = (item) => {
  playingItem.value = item
}

const refreshLibrary = () => {
  if (libraryRef.value) libraryRef.value.loadLibrary()
}
</script>

<template>
  <header>
    <h1>HomeYOD</h1>
    <nav>
      <button :class="{ active: activeTab === 'downloader' }" @click="activeTab = 'downloader'">Downloader</button>
      <button :class="{ active: activeTab === 'library' }" @click="activeTab = 'library'">Media Library</button>
    </nav>
  </header>

  <main>
    <DownloaderTab v-show="activeTab === 'downloader'" />
    <LibraryTab v-show="activeTab === 'library'" ref="libraryRef" @play="handlePlay" />
  </main>

  <PlayerModal :item="playingItem" @close="playingItem = null" @refresh-library="refreshLibrary" />
</template>