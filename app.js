/* ==========================================================================
   CLIENT CONTROLLER - YTD PRO
   ========================================================================== */

document.addEventListener('DOMContentLoaded', () => {
    // State Tracker
    const state = {
        videoDetails: null,
        formats: [],
        queue: [],
        pollingActive: false,
        pollingInterval: null
    };

    // DOM Element Selectors
    const elements = {
        html: document.documentElement,
        themeToggle: document.getElementById('theme-toggle'),
        themeIcon: document.getElementById('theme-icon'),
        
        urlInput: document.getElementById('url-input'),
        clearBtn: document.getElementById('clear-btn'),
        pasteBtn: document.getElementById('paste-btn'),
        getVideoBtn: document.getElementById('get-video-btn'),
        searchBtnIcon: document.getElementById('search-btn-icon'),
        searchBtnText: document.getElementById('search-btn-text'),
        
        skeletonLoader: document.getElementById('skeleton-loader'),
        previewSection: document.getElementById('preview-section'),
        videoThumbnail: document.getElementById('video-thumbnail'),
        videoDuration: document.getElementById('video-duration'),
        videoTitle: document.getElementById('video-title'),
        videoAuthor: document.getElementById('video-author'),
        qualitySelect: document.getElementById('quality-select'),
        downloadBtn: document.getElementById('download-btn'),
        
        queueSection: document.getElementById('queue-section'),
        queueList: document.getElementById('queue-list'),
        clearQueueBtn: document.getElementById('clear-queue-btn'),
        
        toastContainer: document.getElementById('toast-container')
    };

    const API_BASE = ''; // Run on the same host

    // ==========================================================================
    // TOAST NOTIFICATION UTILITY
    // ==========================================================================
    function showToast(message, type = 'info') {
        const toast = document.createElement('div');
        toast.className = `toast toast-${type}`;
        
        let icon = 'info_outline_rounded';
        let title = 'Information';
        if (type === 'success') {
            icon = 'check_circle_outline_rounded';
            title = 'Success';
        } else if (type === 'error') {
            icon = 'error_outline_rounded';
            title = 'Error';
        }
        
        toast.innerHTML = `
            <div class="toast-icon-box">
                <span class="material-icons-round">${icon}</span>
            </div>
            <div class="toast-content">
                <div class="toast-title">${title}</div>
                <div class="toast-message">${message}</div>
            </div>
            <button class="toast-close">
                <span class="material-icons-round" style="font-size: 16px;">close</span>
            </button>
        `;
        
        // Append to container
        elements.toastContainer.appendChild(toast);
        
        // Close event
        const closeBtn = toast.querySelector('.toast-close');
        closeBtn.addEventListener('click', () => {
            dismissToast(toast);
        });
        
        // Auto-dismiss after 4 seconds
        setTimeout(() => {
            dismissToast(toast);
        }, 4000);
    }
    
    function dismissToast(toast) {
        if (toast.parentNode) {
            toast.classList.add('toast-exit');
            toast.addEventListener('animationend', () => {
                toast.remove();
            });
        }
    }

    // ==========================================================================
    // THEME SYSTEM
    // ==========================================================================
    function initTheme() {
        const savedTheme = localStorage.getItem('theme') || 'dark';
        elements.html.setAttribute('data-theme', savedTheme);
        updateThemeIcon(savedTheme);
    }

    function toggleTheme() {
        const currentTheme = elements.html.getAttribute('data-theme');
        const newTheme = currentTheme === 'dark' ? 'light' : 'dark';
        elements.html.setAttribute('data-theme', newTheme);
        localStorage.setItem('theme', newTheme);
        updateThemeIcon(newTheme);
        showToast(`Theme switched to ${newTheme} mode`, 'info');
    }

    function updateThemeIcon(theme) {
        if (theme === 'dark') {
            elements.themeIcon.textContent = 'light_mode';
        } else {
            elements.themeIcon.textContent = 'dark_mode';
        }
    }

    elements.themeToggle.addEventListener('click', toggleTheme);
    initTheme();

    // ==========================================================================
    // INPUT UTILITIES
    // ==========================================================================
    elements.urlInput.addEventListener('input', () => {
        const value = elements.urlInput.value.trim();
        if (value.length > 0) {
            elements.clearBtn.classList.remove('hide');
        } else {
            elements.clearBtn.classList.add('hide');
        }
    });

    elements.clearBtn.addEventListener('click', () => {
        elements.urlInput.value = '';
        elements.clearBtn.classList.add('hide');
        elements.urlInput.focus();
        resetSearchPreview();
    });

    elements.pasteBtn.addEventListener('click', async () => {
        try {
            const text = await navigator.clipboard.readText();
            if (text) {
                elements.urlInput.value = text;
                elements.clearBtn.classList.remove('hide');
                elements.urlInput.focus();
                showToast('URL pasted from clipboard', 'info');
            } else {
                showToast('Clipboard is empty or does not contain text', 'error');
            }
        } catch (err) {
            showToast('Unable to read clipboard. Please paste manually.', 'error');
        }
    });

    function resetSearchPreview() {
        state.videoDetails = null;
        state.formats = [];
        elements.previewSection.classList.add('hide');
    }

    // ==========================================================================
    // API CALLS & CORE LOGIC
    // ==========================================================================
    
    // 1. Fetch Video Metadata
    async function getVideoDetails() {
        const url = elements.urlInput.value.trim();
        if (!url) {
            showToast('Please enter a YouTube video URL.', 'error');
            return;
        }

        // UI state transitions (loading)
        resetSearchPreview();
        elements.skeletonLoader.classList.remove('hide');
        setSearchLoadingState(true);

        try {
            const response = await fetch(`${API_BASE}/api/video-info`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ url })
            });

            const data = await response.json();
            elements.skeletonLoader.classList.add('hide');
            setSearchLoadingState(false);

            if (response.ok && data.status === 'success') {
                state.videoDetails = data.video;
                state.formats = data.formats;
                populatePreviewCard(data.video, data.formats);
                showToast('Video details retrieved successfully!', 'success');
            } else {
                showToast(data.message || 'Failed to retrieve video details.', 'error');
            }
        } catch (err) {
            elements.skeletonLoader.classList.add('hide');
            setSearchLoadingState(false);
            showToast('Network error. Is the server running?', 'error');
        }
    }

    function setSearchLoadingState(isLoading) {
        if (isLoading) {
            elements.getVideoBtn.disabled = true;
            elements.searchBtnIcon.textContent = 'hourglass_empty';
            elements.searchBtnText.textContent = 'Fetching...';
        } else {
            elements.getVideoBtn.disabled = false;
            elements.searchBtnIcon.textContent = 'search';
            elements.searchBtnText.textContent = 'Get Video';
        }
    }

    function populatePreviewCard(video, formats) {
        elements.videoThumbnail.src = video.thumbnail;
        elements.videoDuration.textContent = video.duration;
        elements.videoTitle.textContent = video.title;
        elements.videoAuthor.textContent = video.author;

        // Clear and rebuild selects
        elements.qualitySelect.innerHTML = '';
        formats.forEach(f => {
            const opt = document.createElement('option');
            opt.value = f.id;
            opt.textContent = f.label;
            elements.qualitySelect.appendChild(opt);
        });

        elements.previewSection.classList.remove('hide');
        elements.previewSection.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
    }

    elements.getVideoBtn.addEventListener('click', getVideoDetails);
    
    // Allow triggering via "Enter" key inside text field
    elements.urlInput.addEventListener('keydown', (e) => {
        if (e.key === 'Enter') {
            getVideoDetails();
        }
    });

    // 2. Start Video Download
    async function triggerDownload() {
        const video = state.videoDetails;
        const formatId = elements.qualitySelect.value;
        const url = elements.urlInput.value.trim();

        if (!video || !url) return;

        showToast('Download request queued! Saving to Downloads.', 'success');

        try {
            const response = await fetch(`${API_BASE}/api/download`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                    url: url,
                    format_id: formatId,
                    video_id: video.id,
                    title: video.title,
                    thumbnail: video.thumbnail,
                    author: video.author
                })
            });

            const data = await response.json();
            if (response.ok && data.status === 'success') {
                // Instantly reveal queue panel and update list
                elements.queueSection.classList.remove('hide');
                updateQueue();
                startPolling();
            } else {
                showToast(data.message || 'Failed to start download.', 'error');
            }
        } catch (err) {
            showToast('Failed to connect to backend server.', 'error');
        }
    }

    elements.downloadBtn.addEventListener('click', triggerDownload);

    // ==========================================================================
    // QUEUE POLLING & RENDERING SYSTEM
    // ==========================================================================
    async function updateQueue() {
        try {
            const response = await fetch(`${API_BASE}/api/queue`);
            const data = await response.json();
            
            if (response.ok && data.status === 'success') {
                state.queue = data.queue;
                renderQueueList(data.queue);
                
                // If there are active downloads in the queue, keep polling. Otherwise, stop.
                const hasActive = data.queue.some(task => 
                    task.status === 'downloading' || task.status === 'waiting'
                );
                
                if (!hasActive && state.pollingActive) {
                    stopPolling();
                } else if (hasActive && !state.pollingActive) {
                    startPolling();
                }
                
                if (data.queue.length > 0) {
                    elements.queueSection.classList.remove('hide');
                }
            }
        } catch (err) {
            console.error('Error fetching queue status:', err);
        }
    }

    function renderQueueList(queue) {
        if (queue.length === 0) {
            elements.queueList.innerHTML = `
                <div class="empty-queue-msg" style="text-align: center; color: var(--text-muted); padding: 24px; font-weight: 500;">
                    No downloads in your session queue.
                </div>
            `;
            return;
        }

        // Cache scroll height to prevent jumpiness on redraws
        elements.queueList.innerHTML = '';
        
        queue.forEach(task => {
            const card = document.createElement('div');
            card.className = 'queue-item';
            
            let statusBadge = '';
            let progressMetrics = '';
            let statusTextClass = '';
            
            // Format percentage
            const percent = (task.progress * 100).toFixed(1);
            
            if (task.status === 'waiting') {
                statusBadge = `
                    <div class="queue-status status-waiting">
                        <div class="status-dot"></div>
                        <span>Waiting</span>
                    </div>
                `;
                progressMetrics = `<div class="queue-progress-metrics"><span>Waiting in queue...</span></div>`;
            } else if (task.status === 'downloading') {
                statusBadge = `
                    <div class="queue-status status-downloading">
                        <div class="status-dot"></div>
                        <span>Downloading</span>
                    </div>
                `;
                progressMetrics = `
                    <div class="queue-progress-metrics">
                        <span>Speed: <span class="metric-highlight">${task.speed}</span></span>
                        <span>${percent}%</span>
                        <span>ETA: <span class="metric-highlight">${task.remainingTime}</span></span>
                    </div>
                `;
            } else if (task.status === 'completed') {
                statusBadge = `
                    <div class="queue-status status-completed">
                        <div class="status-dot"></div>
                        <span>Completed</span>
                    </div>
                `;
                progressMetrics = `
                    <div class="queue-progress-metrics">
    
                        <span style="color: var(--success-color); font-weight: 700;">Saved to Downloads</span>
        <span>100%</span>
                    </div>
                `;
            } else if (task.status === 'failed') {
                statusBadge = `
                    <div class="queue-status status-failed">
                        <div class="status-dot"></div>
                        <span>Failed</span>
                    </div>
                `;
                progressMetrics = `
                    <div class="error-details" title="${task.error || 'Unknown Error'}">
                        Error: ${task.error || 'Connection Timeout'}
                    </div>
                `;
            }

            card.innerHTML = `
                <div class="queue-item-thumb">
                    <img src="${task.thumbnail || 'https://images.unsplash.com/photo-1611162617213-7d7a39e9b1d7?w=150'}" alt="Thumb">
                </div>
                
                <div class="queue-item-info">
                    <div class="queue-item-meta">
                        <div class="queue-item-title" title="${task.title}">${task.title}</div>
                        <div class="queue-item-quality">${task.quality}</div>
                    </div>
                    
                    <div class="queue-progress-container">
                        <div class="progress-bar-bg">
                            <div class="progress-bar-fill" style="width: ${task.progress * 100}%"></div>
                        </div>
                        ${progressMetrics}
                    </div>
                </div>
                
                <div style="display: flex; flex-direction: column; align-items: flex-end; gap: 8px;">
                    ${statusBadge}
                    <button class="queue-remove-btn" data-id="${task.id}" tooltip="Remove">
                        <span class="material-icons-round" style="font-size: 20px;">delete_outline</span>
                    </button>
                </div>
            `;
            
            // Hook delete button click
            const removeBtn = card.querySelector('.queue-remove-btn');
            removeBtn.addEventListener('click', async (e) => {
                e.stopPropagation();
                await removeQueueTask(task.id);
            });
            
            elements.queueList.appendChild(card);
        });
    }

    async function removeQueueTask(taskId) {
        try {
            const response = await fetch(`${API_BASE}/api/queue/remove/${taskId}`, {
                method: 'POST'
            });
            if (response.ok) {
                showToast('Task removed from queue list', 'info');
                updateQueue();
            }
        } catch (err) {
            console.error('Failed to remove task:', err);
        }
    }

    // Clear completed or failed tasks
    elements.clearQueueBtn.addEventListener('click', async () => {
        try {
            const response = await fetch(`${API_BASE}/api/queue/clear`, {
                method: 'POST'
            });
            if (response.ok) {
                showToast('Queue cleaned successfully', 'success');
                updateQueue();
            }
        } catch (err) {
            console.error('Failed to clear queue:', err);
        }
    });

    // Polling Loop Controllers
    function startPolling() {
        if (state.pollingActive) return;
        state.pollingActive = true;
        
        // Poll every 500ms for ultra-smooth progress bars
        state.pollingInterval = setInterval(updateQueue, 500);
    }

    function stopPolling() {
        if (!state.pollingActive) return;
        state.pollingActive = false;
        clearInterval(state.pollingInterval);
        state.pollingInterval = null;
    }

    // Initial check of queue status on app boot
    updateQueue();
});
