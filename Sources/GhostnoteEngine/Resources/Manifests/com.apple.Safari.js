// Returns the address of the front tab of the front Safari window as the page scope.
JSON.stringify([{ level: "page", url: Application("Safari").windows[0].currentTab().url() }]);
