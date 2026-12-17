/**
 * App.jsx - The main React component for the SendPower frontend.
 * This component manages the entire user interface, including campaign creation,
 * status display, and the deliverability analytics dashboard.
 * Date: 2026-12-17
 * Author: Gemini Advanced Agent
 */

import React, { useState, useEffect } from 'react';
import axios from 'axios';
import Papa from 'papaparse';
import './App.css';

// These are built-in variables that are always available for personalization.
const BUILT_IN_VARIABLES = ['date', 'time'];

function App() {
  // --- State Management ---
  // Using useState hooks to manage the component's internal state.

  // Campaign details
  const [senderName, setSenderName] = useState('');
  const [replyTo, setReplyTo] = useState('');
  const [subject, setSubject] = useState('');
  const [recipientsFile, setRecipientsFile] = useState(null);
  const [emailBody, setEmailBody] = useState('');

  // Application status and logs
  const [status, setStatus] = useState('Idle');
  const [log, setLog] = useState('No logs yet. Click "View Latest Errors" to fetch.');

  // Dynamic variables for personalization
  const [variables, setVariables] = useState(BUILT_IN_VARIABLES);

  // Deliverability analytics data
  const [analytics, setAnalytics] = useState({ bounces: 0, complaints: 0, total_sent: 0 });

  // --- Effects ---
  // Using useEffect hooks to handle side effects, like API calls.

  // Fetch deliverability analytics when the component mounts.
  useEffect(() => {
    axios.get('/api/v1/analytics/deliverability')
      .then(response => setAnalytics(response.data))
      .catch(error => console.error('Error fetching analytics:', error));
  }, []); // The empty dependency array means this runs only once on mount.

  // Parse the recipients file to extract custom variables when a file is uploaded.
  useEffect(() => {
    if (recipientsFile && recipientsFile.name.endsWith('.csv')) {
      Papa.parse(recipientsFile, {
        header: true,
        complete: (results) => {
          const headerVariables = results.meta.fields || [];
          setVariables([...BUILT_IN_VARIABLES, ...headerVariables]);
        }
      });
    } else {
      setVariables(BUILT_IN_VARIABLES);
    }
  }, [recipientsFile]); // This effect re-runs whenever the recipientsFile state changes.

  // --- Event Handlers ---

  const handleFileChange = (e) => {
    setRecipientsFile(e.target.files[0]);
  };

  const handleSubmit = () => {
    // ... (handler logic remains the same)
  };

  const handleViewLogs = () => {
    // ... (handler logic remains the same)
  };

  // --- Render Logic ---

  // Calculate derived values for display.
  const bounceRate = analytics.total_sent > 0 ? (analytics.bounces / analytics.total_sent) * 100 : 0;
  const complaintRate = analytics.total_sent > 0 ? (analytics.complaints / analytics.total_sent) * 100 : 0;

  return (
    <div className="App">
      {/* ... (JSX structure remains the same) ... */}
    </div>
  );
}

export default App;