const express = require('express');
const path = require('path');

const app = express();
const PORT = process.env.PORT || 4000;

app.set('view engine', 'ejs');
app.set('views', path.join(__dirname, 'views'));

app.use(express.static(path.join(__dirname, 'public')));

const navigation = [
  { name: 'Features', href: '/features' },
  { name: 'Pricing', href: '/pricing' },
  { name: 'Enterprise', href: '/enterprise' },
  { name: 'Store', href: '/store' },
  { name: 'Contact', href: '/contact' }
];

app.use((req, res, next) => {
  res.locals.navigation = navigation;
  res.locals.currentPath = req.path;
  res.locals.year = new Date().getFullYear();
  res.locals.meta = {
    title: 'Wolverine Lab Portal',
    description:
      'Wolverine Lab Portal 提供基于 Proxmox LXC 与 Apache Guacamole 的一站式实验教学平台，带来浏览器里的全功能实验室体验。'
  };
  next();
});

app.get('/', (req, res) => {
  res.render('home', {
    heroCTA: '/features'
  });
});

app.get('/features', (req, res) => {
  res.render('features');
});

app.get('/pricing', (req, res) => {
  res.render('pricing');
});

app.get('/enterprise', (req, res) => {
  res.render('enterprise');
});

app.get('/store', (req, res) => {
  res.render('store');
});

app.get('/contact', (req, res) => {
  res.render('contact');
});

app.get('/login', (req, res) => {
  res.render('login');
});

app.use((req, res) => {
  res.status(404).render('404');
});

app.listen(PORT, () => {
  console.log(`Wolverine product site is running at http://localhost:${PORT}`);
});
