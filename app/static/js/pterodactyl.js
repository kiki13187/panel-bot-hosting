/**
 * Pterodactyl-inspired JavaScript for Bot Panel
 * Modern interactions and animations
 */

class PterodactylUI {
  constructor() {
    this.init();
  }

  init() {
    this.setupEventListeners();
    this.initializeComponents();
    this.setupAnimations();
    this.setupKeyboardShortcuts();
    this.initializeTooltips();
    this.setupLoadingStates();
  }

  setupEventListeners() {
    // Navigation
    document.querySelectorAll('.nav-item').forEach(item => {
      item.addEventListener('click', (e) => this.handleNavigation(e));
    });

    // Form inputs
    document.querySelectorAll('.form-input, .form-textarea, .form-select').forEach(input => {
      input.addEventListener('focus', (e) => this.handleInputFocus(e));
      input.addEventListener('blur', (e) => this.handleInputBlur(e));
    });

    // Buttons
    document.querySelectorAll('.btn').forEach(button => {
      button.addEventListener('click', (e) => this.handleButtonClick(e));
    });

    // Modals
    document.querySelectorAll('.modal').forEach(modal => {
      modal.addEventListener('click', (e) => this.handleModalClick(e));
    });

    // Cards
    document.querySelectorAll('.card-hover').forEach(card => {
      card.addEventListener('mouseenter', (e) => this.handleCardHover(e, true));
      card.addEventListener('mouseleave', (e) => this.handleCardHover(e, false));
    });

    // Window events
    window.addEventListener('scroll', () => this.handleScroll());
    window.addEventListener('resize', () => this.handleResize());
  }

  initializeComponents() {
    this.initializeCharts();
    this.initializeProgressBars();
    this.initializeStatusIndicators();
    this.initializeFileExplorer();
    this.initializeConsole();
    this.initializeNotifications();
  }

  setupAnimations() {
    // Intersection Observer for fade-in animations
    const observerOptions = {
      threshold: 0.1,
      rootMargin: '0px 0px -50px 0px'
    };

    const observer = new IntersectionObserver((entries) => {
      entries.forEach(entry => {
        if (entry.isIntersecting) {
          entry.target.classList.add('fade-in-up');
          observer.unobserve(entry.target);
        }
      });
    }, observerOptions);

    document.querySelectorAll('.fade-in-trigger').forEach(el => {
      observer.observe(el);
    });

    // Stagger animations for lists
    document.querySelectorAll('.stagger-animation').forEach(container => {
      this.staggerAnimate(container.children);
    });
  }

  setupKeyboardShortcuts() {
    document.addEventListener('keydown', (e) => {
      // Ctrl/Cmd + K for search
      if ((e.ctrlKey || e.metaKey) && e.key === 'k') {
        e.preventDefault();
        this.openSearch();
      }

      // Ctrl/Cmd + / for help
      if ((e.ctrlKey || e.metaKey) && e.key === '/') {
        e.preventDefault();
        this.showHelp();
      }

      // Escape to close modals
      if (e.key === 'Escape') {
        this.closeAllModals();
      }

      // Ctrl/Cmd + Enter to submit forms
      if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') {
        const activeElement = document.activeElement;
        if (activeElement && activeElement.form) {
          activeElement.form.submit();
        }
      }
    });
  }

  initializeTooltips() {
    document.querySelectorAll('[data-tooltip]').forEach(element => {
      element.classList.add('tooltip');
    });
  }

  setupLoadingStates() {
    // Add loading states to forms
    document.querySelectorAll('form').forEach(form => {
      form.addEventListener('submit', (e) => {
        const submitButton = form.querySelector('button[type="submit"]');
        if (submitButton) {
          this.setButtonLoading(submitButton, true);
        }
      });
    });
  }

  handleNavigation(e) {
    const item = e.currentTarget;
    const target = item.getAttribute('data-target') || item.getAttribute('onclick').match(/'([^']+)'/)[1];
    
    // Update active state
    document.querySelectorAll('.nav-item').forEach(navItem => {
      navItem.classList.remove('active');
    });
    item.classList.add('active');

    // Show section with animation
    this.showSection(target);
  }

  showSection(sectionId) {
    const sections = document.querySelectorAll('.section');
    const targetSection = document.getElementById(sectionId);

    if (!targetSection) return;

    // Hide all sections
    sections.forEach(section => {
      section.classList.add('hidden');
    });

    // Show target section with animation
    targetSection.classList.remove('hidden');
    targetSection.classList.add('fade-in');

    // Update URL
    history.pushState(null, null, `#${sectionId}`);
  }

  handleInputFocus(e) {
    const input = e.currentTarget;
    const parent = input.closest('.form-group');
    
    if (parent) {
      parent.classList.add('focused');
    }

    // Add floating label effect
    const label = parent?.querySelector('.form-label');
    if (label && input.value === '') {
      label.classList.add('floating');
    }
  }

  handleInputBlur(e) {
    const input = e.currentTarget;
    const parent = input.closest('.form-group');
    
    if (parent) {
      parent.classList.remove('focused');
    }

    // Remove floating label if input is empty
    const label = parent?.querySelector('.form-label');
    if (label && input.value === '') {
      label.classList.remove('floating');
    }
  }

  handleButtonClick(e) {
    const button = e.currentTarget;
    
    // Add ripple effect
    this.createRipple(button, e);

    // Handle loading state
    if (button.classList.contains('btn-loading')) {
      this.setButtonLoading(button, true);
    }
  }

  createRipple(button, event) {
    const ripple = document.createElement('span');
    const rect = button.getBoundingClientRect();
    const size = Math.max(rect.width, rect.height);
    const x = event.clientX - rect.left - size / 2;
    const y = event.clientY - rect.top - size / 2;

    ripple.style.width = ripple.style.height = size + 'px';
    ripple.style.left = x + 'px';
    ripple.style.top = y + 'px';
    ripple.classList.add('ripple');

    button.appendChild(ripple);

    setTimeout(() => {
      ripple.remove();
    }, 600);
  }

  setButtonLoading(button, loading) {
    if (loading) {
      button.disabled = true;
      button.dataset.originalText = button.innerHTML;
      button.innerHTML = '<i class="fas fa-spinner fa-spin mr-2"></i>Chargement...';
      button.classList.add('loading');
    } else {
      button.disabled = false;
      button.innerHTML = button.dataset.originalText || button.innerHTML;
      button.classList.remove('loading');
    }
  }

  handleModalClick(e) {
    const modal = e.currentTarget;
    const modalContent = modal.querySelector('.modal-content');

    if (e.target === modal) {
      this.closeModal(modal);
    }
  }

  openModal(modalId) {
    const modal = document.getElementById(modalId);
    if (modal) {
      modal.classList.add('active');
      document.body.style.overflow = 'hidden';
    }
  }

  closeModal(modal) {
    if (typeof modal === 'string') {
      modal = document.getElementById(modal);
    }
    
    if (modal) {
      modal.classList.remove('active');
      document.body.style.overflow = '';
    }
  }

  closeAllModals() {
    document.querySelectorAll('.modal.active').forEach(modal => {
      this.closeModal(modal);
    });
  }

  handleCardHover(e, entering) {
    const card = e.currentTarget;
    
    if (entering) {
      card.style.transform = 'translateY(-4px) scale(1.02)';
    } else {
      card.style.transform = '';
    }
  }

  handleScroll() {
    const scrolled = window.pageYOffset;
    const header = document.querySelector('nav');
    
    if (header) {
      if (scrolled > 50) {
        header.classList.add('scrolled');
      } else {
        header.classList.remove('scrolled');
      }
    }
  }

  handleResize() {
    // Handle responsive behavior
    if (window.innerWidth < 768) {
      document.body.classList.add('mobile');
    } else {
      document.body.classList.remove('mobile');
    }
  }

  initializeCharts() {
    // Initialize Chart.js charts with Pterodactyl styling
    Chart.defaults.color = '#9ca3af';
    Chart.defaults.borderColor = '#374151';
    
    const chartOptions = {
      responsive: true,
      maintainAspectRatio: false,
      plugins: {
        legend: {
          display: false
        }
      },
      scales: {
        x: {
          grid: {
            color: 'rgba(255, 255, 255, 0.1)'
          },
          ticks: {
            color: '#9ca3af'
          }
        },
        y: {
          grid: {
            color: 'rgba(255, 255, 255, 0.1)'
          },
          ticks: {
            color: '#9ca3af'
          }
        }
      }
    };

    // Apply to existing charts
    if (window.cpuChart) {
      window.cpuChart.options = { ...window.cpuChart.options, ...chartOptions };
    }
    if (window.ramChart) {
      window.ramChart.options = { ...window.ramChart.options, ...chartOptions };
    }
  }

  initializeProgressBars() {
    document.querySelectorAll('.progress-bar').forEach(bar => {
      const width = bar.style.width;
      bar.style.width = '0';
      
      setTimeout(() => {
        bar.style.width = width;
      }, 100);
    });
  }

  initializeStatusIndicators() {
    document.querySelectorAll('.status').forEach(indicator => {
      const status = indicator.classList.contains('status-online') ? 'online' :
                    indicator.classList.contains('status-offline') ? 'offline' :
                    indicator.classList.contains('status-starting') ? 'starting' :
                    indicator.classList.contains('status-error') ? 'error' : 'pending';

      this.updateStatusIndicator(indicator, status);
    });
  }

  updateStatusIndicator(indicator, status) {
    // Remove all status classes
    indicator.classList.remove('status-online', 'status-offline', 'status-starting', 'status-error', 'status-pending');
    
    // Add new status class
    indicator.classList.add(`status-${status}`);
    
    // Update text if needed
    const statusText = {
      online: 'En ligne',
      offline: 'Hors ligne',
      starting: 'Démarrage',
      error: 'Erreur',
      pending: 'En attente'
    };
    
    if (indicator.dataset.updateText) {
      indicator.textContent = statusText[status] || status;
    }
  }

  initializeFileExplorer() {
    const fileItems = document.querySelectorAll('.file-item');
    
    fileItems.forEach(item => {
      item.addEventListener('click', (e) => {
        if (e.shiftKey) {
          // Multi-select with shift
          this.handleFileMultiSelect(item, e);
        } else if (e.ctrlKey || e.metaKey) {
          // Multi-select with ctrl/cmd
          this.handleFileMultiSelect(item, e);
        } else {
          // Single select
          this.handleFileSelect(item);
        }
      });

      item.addEventListener('dblclick', (e) => {
        this.handleFileOpen(item);
      });

      item.addEventListener('contextmenu', (e) => {
        e.preventDefault();
        this.showFileContextMenu(item, e);
      });
    });
  }

  handleFileSelect(item) {
    document.querySelectorAll('.file-item').forEach(fileItem => {
      fileItem.classList.remove('selected');
    });
    item.classList.add('selected');
  }

  handleFileMultiSelect(item, e) {
    e.preventDefault();
    item.classList.toggle('selected');
  }

  handleFileOpen(item) {
    const fileType = item.dataset.type;
    const fileName = item.dataset.name;
    
    if (fileType === 'dir') {
      this.navigateToDirectory(fileName);
    } else {
      this.openFile(fileName);
    }
  }

  showFileContextMenu(item, event) {
    // Remove existing context menus
    document.querySelectorAll('.context-menu').forEach(menu => menu.remove());

    const menu = document.createElement('div');
    menu.className = 'context-menu glass-dark rounded-lg p-2 shadow-xl';
    menu.style.position = 'fixed';
    menu.style.left = event.pageX + 'px';
    menu.style.top = event.pageY + 'px';
    menu.style.zIndex = '1000';

    const menuItems = [
      { icon: 'fa-download', text: 'Télécharger', action: () => this.downloadFile(item.dataset.name) },
      { icon: 'fa-edit', text: 'Renommer', action: () => this.renameFile(item.dataset.name) },
      { icon: 'fa-copy', text: 'Copier', action: () => this.copyFile(item.dataset.name) },
      { icon: 'fa-trash', text: 'Supprimer', action: () => this.deleteFile(item.dataset.name) }
    ];

    menuItems.forEach(itemData => {
      const menuItem = document.createElement('div');
      menuItem.className = 'context-menu-item px-3 py-2 hover:bg-gray-700 rounded cursor-pointer flex items-center';
      menuItem.innerHTML = `<i class="fas ${itemData.icon} mr-2"></i>${itemData.text}`;
      menuItem.addEventListener('click', () => {
        itemData.action();
        menu.remove();
      });
      menu.appendChild(menuItem);
    });

    document.body.appendChild(menu);

    // Close menu when clicking outside
    setTimeout(() => {
      document.addEventListener('click', function closeMenu() {
        menu.remove();
        document.removeEventListener('click', closeMenu);
      });
    }, 0);
  }

  initializeConsole() {
    const consoleOutput = document.getElementById('consoleOutput');
    if (!consoleOutput) return;

    // Auto-scroll functionality
    const autoScrollCheckbox = document.getElementById('consoleAutoscroll');
    if (autoScrollCheckbox) {
      autoScrollCheckbox.addEventListener('change', (e) => {
        if (e.target.checked) {
          consoleOutput.scrollTop = consoleOutput.scrollHeight;
        }
      });
    }

    // Console command history
    const consoleInput = document.getElementById('consoleInput');
    if (consoleInput) {
      let history = [];
      let historyIndex = -1;

      consoleInput.addEventListener('keydown', (e) => {
        if (e.key === 'Enter') {
          const command = consoleInput.value.trim();
          if (command) {
            this.executeConsoleCommand(command);
            history.push(command);
            historyIndex = history.length;
            consoleInput.value = '';
          }
        } else if (e.key === 'ArrowUp') {
          e.preventDefault();
          if (historyIndex > 0) {
            historyIndex--;
            consoleInput.value = history[historyIndex];
          }
        } else if (e.key === 'ArrowDown') {
          e.preventDefault();
          if (historyIndex < history.length - 1) {
            historyIndex++;
            consoleInput.value = history[historyIndex];
          } else {
            historyIndex = history.length;
            consoleInput.value = '';
          }
        }
      });
    }
  }

  executeConsoleCommand(command) {
    // Send command to server via WebSocket or API
    if (window.socket) {
      window.socket.emit('console_command', {
        bot_id: window.currentBotId,
        command: command
      });
    }
  }

  initializeNotifications() {
    // Check for browser notification permission
    if ('Notification' in window && Notification.permission === 'default') {
      Notification.requestPermission();
    }

    // Setup notification container
    if (!document.getElementById('notificationContainer')) {
      const container = document.createElement('div');
      container.id = 'notificationContainer';
      container.className = 'fixed top-4 right-4 z-50 space-y-2';
      document.body.appendChild(container);
    }
  }

  showNotification(message, type = 'info', duration = 5000) {
    const container = document.getElementById('notificationContainer');
    if (!container) return;

    const notification = document.createElement('div');
    notification.className = `notification glass-dark rounded-lg p-4 shadow-lg slide-in-right max-w-sm`;
    
    const icons = {
      success: 'fa-check-circle',
      error: 'fa-exclamation-circle',
      warning: 'fa-exclamation-triangle',
      info: 'fa-info-circle'
    };

    const colors = {
      success: 'text-green-400',
      error: 'text-red-400',
      warning: 'text-yellow-400',
      info: 'text-blue-400'
    };

    notification.innerHTML = `
      <div class="flex items-start">
        <i class="fas ${icons[type]} ${colors[type]} mt-1 mr-3"></i>
        <div class="flex-1">
          <p class="text-sm text-white">${message}</p>
        </div>
        <button class="ml-3 text-gray-400 hover:text-white" onclick="this.parentElement.parentElement.remove()">
          <i class="fas fa-times"></i>
        </button>
      </div>
    `;

    container.appendChild(notification);

    // Auto-remove after duration
    setTimeout(() => {
      notification.classList.add('fade-out');
      setTimeout(() => notification.remove(), 300);
    }, duration);

    // Browser notification if permission granted
    if (Notification.permission === 'granted') {
      new Notification(message, {
        body: type,
        icon: '/static/img/logo.png'
      });
    }
  }

  staggerAnimate(elements) {
    Array.from(elements).forEach((element, index) => {
      setTimeout(() => {
        element.classList.add('fade-in-up');
      }, index * 100);
    });
  }

  openSearch() {
    // Implement search modal or overlay
    this.showNotification('Recherche non implémentée', 'info');
  }

  showHelp() {
    // Implement help modal
    this.showNotification('Aide non implémentée', 'info');
  }

  // Utility methods
  debounce(func, wait) {
    let timeout;
    return function executedFunction(...args) {
      const later = () => {
        clearTimeout(timeout);
        func(...args);
      };
      clearTimeout(timeout);
      timeout = setTimeout(later, wait);
    };
  }

  throttle(func, limit) {
    let inThrottle;
    return function() {
      const args = arguments;
      const context = this;
      if (!inThrottle) {
        func.apply(context, args);
        inThrottle = true;
        setTimeout(() => inThrottle = false, limit);
      }
    };
  }

  formatBytes(bytes, decimals = 2) {
    if (bytes === 0) return '0 Bytes';
    const k = 1024;
    const dm = decimals < 0 ? 0 : decimals;
    const sizes = ['Bytes', 'KB', 'MB', 'GB', 'TB', 'PB', 'EB', 'ZB', 'YB'];
    const i = Math.floor(Math.log(bytes) / Math.log(k));
    return parseFloat((bytes / Math.pow(k, i)).toFixed(dm)) + ' ' + sizes[i];
  }

  formatDuration(seconds) {
    const hours = Math.floor(seconds / 3600);
    const minutes = Math.floor((seconds % 3600) / 60);
    const secs = Math.floor(seconds % 60);

    if (hours > 0) {
      return `${hours}h ${minutes}m ${secs}s`;
    } else if (minutes > 0) {
      return `${minutes}m ${secs}s`;
    } else {
      return `${secs}s`;
    }
  }

  copyToClipboard(text) {
    navigator.clipboard.writeText(text).then(() => {
      this.showNotification('Copié dans le presse-papiers', 'success', 2000);
    }).catch(() => {
      // Fallback for older browsers
      const textArea = document.createElement('textarea');
      textArea.value = text;
      document.body.appendChild(textArea);
      textArea.select();
      document.execCommand('copy');
      document.body.removeChild(textArea);
      this.showNotification('Copié dans le presse-papiers', 'success', 2000);
    });
  }
}

// Initialize the UI when DOM is ready
document.addEventListener('DOMContentLoaded', () => {
  window.pterodactylUI = new PterodactylUI();
});

// Export for use in other scripts
if (typeof module !== 'undefined' && module.exports) {
  module.exports = PterodactylUI;
}
